' TIC TAC TOE - RC700 MODBUS TCP ADAPTER v1.0
' Replaces the previously empty Main.prg. Keep the other two PRG files.
' Normal tasks only. Starting main enables communication, not robot motion.
' Run TTT_MB_Test for logic-only commissioning; TTT_MB_Stop closes the service.
' HMI -> Epson: InW 32=packed request, 33=heartbeat, 34=diagnostic echo.
' Epson -> HMI: OutW 32..60. See MODBUS_MAP.csv for all addresses.
' Timer 12 is reserved here. Existing motion timers 10 and 11 are untouched.
' Compiling and commissioning in Epson RC+ are required.

Global Boolean g_MB_Active, g_MB_Link, g_MB_AllowRobot
Global Boolean g_MB_SessionExited, g_MB_StopRequested
Global Integer g_MB_Mode, g_MB_AckCode, g_MB_DoneCode
Global Integer g_MB_Revision, g_MB_TransportError
Global Long g_MB_AckFrame, g_MB_DoneFrame, g_MB_PendingFrame
Global Integer g_MB_PendingCommand

Long m_MB_LastFrame, m_MB_LastHeartbeat
Integer m_MB_LastSequence

Function main
    Call TTT_MB_Run
Fend

Function TTT_MB_Run
    Call TTT_MB_Service(True)
Fend

Function TTT_MB_Test
    Call TTT_MB_Service(False)
Fend

Function TTT_MB_Service(allowRobot As Boolean)
    Long ioProbe
    OnErr GoTo mbFault
    If g_MB_Active Or TaskState(TTT_MB_Session) <> 0 Then
        Print "Modbus service/session is already active."
        Exit Function
    EndIf
    If g_HMIActive Or g_Busy Or g_Ready Or g_Fault Or g_MoveCount <> 0 Then
        Print "Finish the existing session and reconcile faults before Modbus."
        Exit Function
    EndIf
    If TaskState(TTT_HMI_Open) <> 0 Or TaskState(TTT_main) <> 0 Or TaskState(TTT_RobotGame) <> 0 Or TaskState(TTT_CheckPhysicalSetup) <> 0 Then
        Print "Another Tic Tac Toe entry is running."
        Exit Function
    EndIf
    ' Probe actual word reads; IODef is not an availability test here.
    ' The existing error handler aborts startup if a read fails.
    ' These are reads only. Signature/echo checks still verify Modbus mapping.
    ioProbe = InW(32)
    ioProbe = InW(34)
    ioProbe = OutW(60)

    g_MB_AllowRobot = allowRobot
    g_MB_Link = False
    g_MB_Mode = 0
    g_MB_TransportError = 0
    g_MB_Revision = 0
    g_MB_PendingFrame = 0
    g_MB_PendingCommand = 0
    g_MB_DoneFrame = 0
    g_MB_DoneCode = 0
    g_MB_StopRequested = False
    g_MB_SessionExited = True
    g_Column = 3
    g_Row = 1
    g_Request = 0
    m_MB_LastHeartbeat = InW(33)
    Call TTT_MB_Synchronize
    TmReset 12
    g_MB_Active = True
    Print "Modbus service ready. No session or robot motion has been started."
    If Not allowRobot Then
        Print "COMMISSIONING: physical robot start is disabled."
    EndIf

    Do
        If g_MB_StopRequested Then
            If Not g_HMIActive And Not g_Busy And Not g_Fault And g_MoveCount = 0 And g_MB_PendingFrame = 0 And TaskState(TTT_MB_Session) = 0 Then
                Exit Do
            EndIf
            ' Recheck ownership in this task before closing the service.
            g_MB_StopRequested = False
        EndIf
        Call TTT_MB_Heartbeat
        Call TTT_MB_Complete
        Call TTT_MB_Receive
        Call TTT_MB_Publish
        Wait .02
    Loop
    g_MB_Active = False
    g_MB_Link = False
    Call TTT_MB_Publish
    Print "Modbus service stopped. GUI entry TTT_HMI_Open is available."
    Exit Function

mbFault:
    g_MB_TransportError = Err
    g_Fault = True
    g_Ready = False
    g_MB_Link = False
    g_MB_Active = False
    Print "MODBUS ADAPTER ERROR: ", g_MB_TransportError
    Print "No automatic retry, reset, release, or recovery is performed."
    Print "Use RC+ to inspect the tasks and reconcile the physical pieces."
Fend

Function TTT_MB_Stop
    If Not g_MB_Active Then
        Print "Modbus service is not active."
        Exit Function
    EndIf
    If g_HMIActive Or g_Busy Or g_Fault Or g_MoveCount <> 0 Or g_MB_PendingFrame <> 0 Or TaskState(TTT_MB_Session) <> 0 Then
        Print "Collect pieces and End the session before stopping the service."
        Exit Function
    EndIf
    g_MB_StopRequested = True
Fend

Function TTT_MB_Synchronize
    ' Consume the held frame without executing it again. Preserve a known ACK.
    m_MB_LastFrame = InW(32)
    m_MB_LastSequence = Fix(m_MB_LastFrame / 256)
    g_MB_AckFrame = m_MB_LastFrame
    g_MB_AckCode = 18
    If m_MB_LastFrame <> 0 Then
        If m_MB_LastFrame = g_MB_PendingFrame Or m_MB_LastFrame = g_MB_DoneFrame Then
            g_MB_AckCode = 1
        EndIf
    EndIf
Fend

Function TTT_MB_Heartbeat
    Long heartbeat
    heartbeat = InW(33)
    If heartbeat <> m_MB_LastHeartbeat Then
        m_MB_LastHeartbeat = heartbeat
        TmReset 12
        If Not g_MB_Link Then
            Call TTT_MB_Synchronize
        EndIf
        g_MB_Link = True
    ElseIf Tmr(12) > 3 Then
        g_MB_Link = False
    EndIf
Fend

Function TTT_MB_Healthy As Boolean
    Integer state
    TTT_MB_Healthy = False
    If Not g_MB_Active Or Not g_MB_Link Or g_MB_StopRequested Then
        Exit Function
    EndIf
    If g_Fault Or ErrorOn Or EStopOn Then
        Exit Function
    EndIf
    state = TaskState(TTT_MB_Session)
    If state <> 0 And state <> 1 And state <> 2 Then
        Exit Function
    EndIf
    TTT_MB_Healthy = True
Fend

Function TTT_MB_CanStart As Boolean
    TTT_MB_CanStart = False
    If Not TTT_MB_Healthy() Then
        Exit Function
    EndIf
    If g_HMIActive Or g_Busy Or g_Ready Or g_MoveCount <> 0 Or g_MB_PendingFrame <> 0 Then
        Exit Function
    EndIf
    If TaskState(TTT_MB_Session) <> 0 Then
        Exit Function
    EndIf
    TTT_MB_CanStart = True
Fend

Function TTT_MB_CanRequest As Boolean
    Integer state
    TTT_MB_CanRequest = False
    If Not TTT_MB_Healthy() Then
        Exit Function
    EndIf
    If Not g_HMIActive Or Not g_Ready Or g_Busy Or g_Request <> 0 Or g_MB_PendingFrame <> 0 Then
        Exit Function
    EndIf
    state = TaskState(TTT_MB_Session)
    If state <> 1 And state <> 2 Then
        Exit Function
    EndIf
    TTT_MB_CanRequest = True
Fend

Function TTT_MB_Receive
    Long frame
    Integer sequence, command, viewColumn, viewRow, cell
    frame = InW(32)
    If frame = m_MB_LastFrame Then
        Exit Function
    EndIf
    m_MB_LastFrame = frame
    g_MB_AckFrame = frame
    sequence = Fix(frame / 256)
    command = frame Mod 256
    g_MB_AckCode = 13
    If sequence < 1 Or sequence > 127 Then
        Exit Function
    EndIf
    If sequence = m_MB_LastSequence Then
        g_MB_AckCode = 17
        Exit Function
    EndIf
    m_MB_LastSequence = sequence
    If Not g_MB_Link Then
        g_MB_AckCode = 10
        Exit Function
    EndIf
    If Not TTT_MB_Healthy() Then
        g_MB_AckCode = 16
        Exit Function
    EndIf
    If g_MB_PendingFrame <> 0 Then
        g_MB_AckCode = 11
        Exit Function
    EndIf

    If command = 10 Or command = 11 Then
        If Not TTT_MB_CanStart() Then
            g_MB_AckCode = 14
            Exit Function
        EndIf
        If command = 11 And Not g_MB_AllowRobot Then
            g_MB_AckCode = 15
            Exit Function
        EndIf
        g_MB_Mode = command - 9
        g_HMIMode = g_MB_Mode
        g_MB_SessionExited = False
        g_HMIActive = True
        g_Ready = False
        g_Busy = True
        g_MB_PendingFrame = frame
        g_MB_PendingCommand = command
        g_MB_AckCode = 1
        Xqt TTT_MB_Session
        Exit Function
    EndIf

    If Not TTT_MB_CanRequest() Then
        g_MB_AckCode = 12
        Exit Function
    EndIf
    If command >= 1 And command <= 9 Then
        If g_Result <> 0 Then
            g_MB_AckCode = 103
            Exit Function
        EndIf
        viewColumn = command
        viewRow = 1
        Do While viewColumn > 3
            viewColumn = viewColumn - 3
            viewRow = viewRow + 1
        Loop
        cell = (viewRow - 1) * 3 + (4 - viewColumn)
        If g_Board(cell) <> 0 Then
            g_MB_AckCode = 102
            Exit Function
        EndIf
        g_Column = 4 - viewColumn
        g_Row = viewRow
        command = 1
    ElseIf command = 20 Then
        If g_MoveCount = 0 Then
            g_MB_AckCode = 12
            Exit Function
        EndIf
        command = 2
    ElseIf command = 90 Then
        If g_MoveCount <> 0 Then
            g_MB_AckCode = 106
            Exit Function
        EndIf
        command = 9
    Else
        g_MB_AckCode = 13
        Exit Function
    EndIf

    g_MB_PendingFrame = frame
    g_MB_PendingCommand = frame Mod 256
    g_MB_AckCode = 1
    g_Ready = False
    g_Busy = True
    ' Publish last: the existing TTT_ReadRequest now owns this command.
    g_Request = command
Fend

Function TTT_MB_Session
    ' Uses the original session initializer, validators, game, and motion code.
    Call TTT_HMI_Run(g_MB_Mode)
    g_MB_SessionExited = True
Fend

Function TTT_MB_Complete
    Boolean finished
    Integer result
    If g_MB_PendingFrame = 0 Then
        Exit Function
    EndIf
    finished = False
    result = 2
    If g_Fault Or ErrorOn Or EStopOn Or TaskState(TTT_MB_Session) = 5 Then
        finished = True
        result = 200
    ElseIf g_MB_PendingCommand = 10 Or g_MB_PendingCommand = 11 Then
        If g_Ready And Not g_Busy Then
            finished = True
        ElseIf g_MB_SessionExited Then
            finished = True
            result = 201
        EndIf
    ElseIf g_MB_PendingCommand = 90 Then
        ' End is complete only AFTER the original parking function returns.
        finished = g_MB_SessionExited
    ElseIf g_Ready And Not g_Busy And g_Request = 0 Then
        finished = True
        If g_LastError <> 0 Then
            result = 100 + g_LastError
        EndIf
    ElseIf g_MB_SessionExited Then
        finished = True
        result = 202
    EndIf
    If finished Then
        g_MB_DoneFrame = g_MB_PendingFrame
        g_MB_DoneCode = result
        If g_MB_PendingCommand = 90 And result = 2 Then
            g_MB_Mode = 0
            g_HMIMode = 0
        EndIf
        g_MB_PendingFrame = 0
        g_MB_PendingCommand = 0
    EndIf
Fend

Function TTT_MB_Flags As Integer
    Integer flags, state
    flags = 0
    state = TaskState(TTT_MB_Session)
    If g_MB_Active Then
        flags = flags + 1
    EndIf
    If g_MB_Link Then
        flags = flags + 2
    EndIf
    If g_HMIActive Then
        flags = flags + 4
    EndIf
    If TTT_MB_CanRequest() Then
        flags = flags + 8
        If g_Result = 0 Then
            flags = flags + 512
        EndIf
        If g_MoveCount > 0 Then
            flags = flags + 1024
        Else
            flags = flags + 2048
        EndIf
    EndIf
    If g_Busy Or g_MB_PendingFrame <> 0 Then
        flags = flags + 16
    EndIf
    If g_Fault Or ErrorOn Or EStopOn Or g_MB_TransportError <> 0 Or state = 5 Then
        flags = flags + 32
    EndIf
    If g_HMIActive And g_MB_Mode = 1 Then
        flags = flags + 64
    ElseIf g_HMIActive And g_MB_Mode = 2 Then
        flags = flags + 128
    EndIf
    If TTT_MB_CanStart() Then
        flags = flags + 256
    EndIf
    If state = 1 Or state = 2 Then
        flags = flags + 4096
    ElseIf state = 3 Or state = 4 Then
        flags = flags + 8192
    EndIf
    If g_MB_AllowRobot Then
        flags = flags + 16384
    EndIf
    TTT_MB_Flags = flags
Fend

Function TTT_MB_Publish
    Integer viewRow, viewColumn, cell, displayCell, controllerError
    g_MB_Revision = g_MB_Revision + 2
    If g_MB_Revision > 30000 Then
        g_MB_Revision = 2
    EndIf
    ' Odd revision marks a write in progress; publish the even value LAST.
    OutW 34, g_MB_Revision - 1
    OutW 32, 12345
    OutW 33, 100
    OutW 35, TTT_MB_Flags()
    OutW 36, g_MB_AckFrame
    OutW 37, g_MB_AckCode
    OutW 38, g_MB_DoneFrame
    OutW 39, g_MB_DoneCode
    OutW 40, g_Player
    OutW 41, g_Result
    OutW 42, g_MoveCount
    OutW 43, 5 - g_UsedX
    OutW 44, 4 - g_UsedO
    OutW 45, g_LastError
    OutW 46, g_ControllerError
    OutW 47, 4 - g_Column
    OutW 48, g_Row
    For viewRow = 1 To 3
        For viewColumn = 1 To 3
            displayCell = (viewRow - 1) * 3 + viewColumn
            cell = (viewRow - 1) * 3 + (4 - viewColumn)
            OutW 48 + displayCell, g_Board(cell)
        Next viewColumn
    Next viewRow
    OutW 58, g_MB_Mode
    controllerError = 0
    If ErrorOn Then
        controllerError = SysErr(0)
    ElseIf g_MB_TransportError <> 0 Then
        controllerError = g_MB_TransportError
    EndIf
    OutW 59, controllerError
    OutW 60, InW(34)
    OutW 34, g_MB_Revision
Fend
