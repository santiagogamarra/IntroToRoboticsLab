' TIC TAC TOE - PHYSICAL BASE v1.0 - Epson RC+ 7.5 / SPEL+
' Based on the existing Tic Tac Toe game and GUI Builder HMI.
' Robot 1 / calibrated Tool 1 / output 8: ON=suction, OFF=release.
' Timed gripping: 0.5 s after ON and OFF. No grip-confirmation input.
' Programmed profile: Power High; Speed 20; Accel 20,20;
' SpeedS 500; AccelS 2500,2500. CP Off; explicit WaitPos.
'
' REQUIRED TAUGHT POINTS (with Tool 1 selected):
' P100: empty-tool standby, at the validated common BASE transfer height.
' P101..109: block contacts, backend board cells 1..9.
' P111..119: token contacts, backend board cells 1..9.
' P201..205: the five individual block source contacts.
' P211..214: the four individual token source contacts.
' P900..903, P980..981 are reserved temporary points, not taught points.
' P0 is not used. No simulation coordinates or point file are supplied.
'
' Entry functions: TTT_main (console logic only),
' TTT_CheckPhysicalSetup (point/target checks only, no motion or I/O),
' TTT_RobotGame (console with physical motion), TTT_HMI_Run (GUI backend).
' Teach/verify points in RC+ and save the physical robot1.pts there.
' The program never redefines, loads, or saves calibration/taught points.
' Locals stored in the taught points are converted with @0 BEFORE setting Z.
' Transfer height is CZ(P100 @0), nominally 110 mm in the simulation.
' Raise the taught P100 height if the physical fixtures require more clearance.
'
' Start physically at P100, with the cup empty, board empty, and all nine
' pieces at their taught sources. No automatic move from an unknown pose.
' Only the operator verifies initial occupancy; this code has no presence input.
' All contacts and P100 must use compatible taught arm configurations.
' The HMI retains the simulation view: display columns 1,2,3 map to backend
' columns 3,2,1. Teach the board using POINT_MAP.csv to preserve that view.
'
' TargetOK checks endpoint reachability only, not full paths/collisions.
' This source has not been compiled or commissioned in Epson RC+ here.
' Validate paths at reduced speed on the physical cell before this profile.
' Six seconds pick-to-place is a target, not a guaranteed cycle time.

Global Integer g_Board(9), g_Origin(9), g_Slot(9)
Global Integer g_Player, g_Result, g_MoveCount, g_UsedX, g_UsedO
Global Integer g_Request, g_Column, g_Row, g_LastError, g_ControllerError
Global Boolean g_Ready, g_Busy, g_Fault
Global Double g_LastPickPlaceSeconds, g_LastTransferSeconds

Boolean m_ConsoleInput, g_MotionEnabled
Double m_TransferZ
String m_PieceName$, m_MotionStage$

Function TTT_main
    If Not TTT_EntryAvailable() Then
        Exit Function
    EndIf
    Call TTT_Configure
    Call TTT_RunSession
Fend

Function TTT_CheckPhysicalSetup
    OnErr GoTo setupFault
    If Not TTT_EntryAvailable() Then
        Exit Function
    EndIf
    Call TTT_Configure
    If TTT_LoadTaughtSetup() Then
        Print "All required points and approach targets passed endpoint checks."
        Print "BASE transfer height from P100: ", m_TransferZ, " mm."
        Print "No motion or vacuum I/O was executed."
        Print "Next: validate full paths in RC+; start the empty robot at P100."
    EndIf
    Exit Function
setupFault:
    g_ControllerError = Err
    Print "SETUP ERROR: ", g_ControllerError
    Print "Stage: ", m_MotionStage$
Fend

Function TTT_RobotGame
    OnErr GoTo robotFault
    If Not TTT_EntryAvailable() Then
        Exit Function
    EndIf
    Call TTT_Configure
    If Not TTT_LoadTaughtSetup() Then
        Exit Function
    EndIf
    If Not TTT_AtStandby() Then
        Exit Function
    EndIf
    g_MotionEnabled = True
    Call TTT_RunSession
    Exit Function
robotFault:
    g_ControllerError = Err
    g_Fault = True
    g_Ready = False
    g_Busy = True
    g_Request = 0
    Print "ROBOT STARTUP ERROR: ", g_ControllerError
    Print "Piece: ", m_PieceName$, " / Stage: ", m_MotionStage$
Fend

Function TTT_EntryAvailable As Boolean
    TTT_EntryAvailable = False
    If g_MB_Active Then
        Print "Modbus owns the game. End its session and run TTT_MB_Stop first."
        Exit Function
    EndIf
    If g_HMIActive Or g_Busy Or g_Ready Or g_Fault Or g_MoveCount <> 0 Then
        Print "Finish the current session or reconcile its fault before running another entry."
        Exit Function
    EndIf
    If TaskState(TTT_HMI_Run) <> 0 Then
        Print "The HMI backend is still running."
        Exit Function
    EndIf
    TTT_EntryAvailable = True
Fend

Function TTT_Configure
    m_ConsoleInput = True
    g_MotionEnabled = False
    m_TransferZ = 0
    m_PieceName$ = ""
    m_MotionStage$ = ""
    g_Fault = False
    g_ControllerError = 0
    g_LastPickPlaceSeconds = 0
    g_LastTransferSeconds = 0
Fend

Function TTT_LoadTaughtSetup As Boolean
    TTT_LoadTaughtSetup = False
    Robot 1
    Tool 1
    AutoLJM Off
    CP Off
    m_MotionStage$ = "Read taught standby and calibrated Tool 1"
    If Not PDef(P100) Then
        Print "Missing P100. Teach standby with Tool 1 before starting."
        Exit Function
    EndIf
    P980 = P100 @0
    m_TransferZ = CZ(P980)
    If Not TTT_CheckAllTargets() Then
        Exit Function
    EndIf
    TTT_LoadTaughtSetup = True
Fend

Function TTT_CheckPoint(pointNumber As Integer) As Boolean
    TTT_CheckPoint = False
    m_MotionStage$ = "Check taught contacts and BASE approach targets"
    If Not PDef(P(pointNumber)) Then
        Print "Undefined taught point: P", pointNumber
        Exit Function
    EndIf
    ' Convert first: :Z must change BASE Z, not a tray's local Z.
    P981 = P(pointNumber) @0
    If pointNumber <> 100 Then
        If CZ(P981) >= m_TransferZ - 1 Then
            Print "P", pointNumber, " must be below the P100 transfer plane."
            Exit Function
        EndIf
    EndIf
    P980 = LJM(P981 :Z(m_TransferZ), Here, 2)
    P981 = LJM(P981, P980, 2)
    If Not TargetOK(P980) Then
        Print "Approach target out of range: P", pointNumber
        Exit Function
    EndIf
    If Not TargetOK(P981) Then
        Print "Contact target out of range: P", pointNumber
        Exit Function
    EndIf
    TTT_CheckPoint = True
Fend

Function TTT_CheckAllTargets As Boolean
    Integer i

    TTT_CheckAllTargets = False
    If Not TTT_CheckPoint(100) Then
        Exit Function
    EndIf
    For i = 101 To 109
        If Not TTT_CheckPoint(i) Then
            Exit Function
        EndIf
    Next i
    For i = 111 To 119
        If Not TTT_CheckPoint(i) Then
            Exit Function
        EndIf
    Next i
    For i = 201 To 205
        If Not TTT_CheckPoint(i) Then
            Exit Function
        EndIf
    Next i
    For i = 211 To 214
        If Not TTT_CheckPoint(i) Then
            Exit Function
        EndIf
    Next i
    TTT_CheckAllTargets = True
Fend

Function TTT_AtStandby As Boolean
    Integer jointNumber
    TTT_AtStandby = False
    m_MotionStage$ = "Check operator-positioned start at P100"
    If Not InPos Then
        Print "Robot is moving. Stop and position the empty tool at P100."
        Exit Function
    EndIf
    ' Joint comparison also rejects a different arm configuration at the same TCP.
    For jointNumber = 1 To 6
        If Abs(Agl(jointNumber) - PAgl(P100 @0, jointNumber)) > 0.5 Then
            Print "Start blocked: position the empty robot at taught P100."
            Print "Joint ", jointNumber, " differs from the taught standby."
            Exit Function
        EndIf
    Next jointNumber
    TTT_AtStandby = True
Fend

Function TTT_MotionProfile
    Power High
    Speed 20
    Accel 20, 20
    SpeedS 500
    AccelS 2500, 2500
Fend

Function TTT_InitMotion
    Robot 1
    Tool 1
    Motor On
    AutoLJM Off
    CP Off
    Call TTT_MotionProfile
    m_MotionStage$ = "Initialize empty cup at taught standby"
    Off 8
    Wait .5
    Print "PHYSICAL GAME: board empty; five blocks and four tokens at sources."
    Print "Vacuum output 8 uses timing only; pickup is not sensor-verified."
Fend

Function TTT_Park
    Call TTT_MotionProfile
    m_MotionStage$ = "Lift before parking"
    P900 = LJM(Here @0 :Z(m_TransferZ), Here, 2)
    Move P900
    WaitPos
    m_MotionStage$ = "Return empty tool to taught P100"
    Move P100 @0
    WaitPos
    Off 8
    Motor Off
Fend

Function TTT_Transfer(sourcePoint As Integer, targetPoint As Integer, pieceType As Integer, pieceSlot As Integer)
    If Not g_MotionEnabled Then
        Print "LOGIC: P", sourcePoint, " -> P", targetPoint
        Exit Function
    EndIf
    If pieceType = 1 Then
        m_PieceName$ = "Block" + LTrim$(Str$(pieceSlot))
    Else
        m_PieceName$ = "Token" + LTrim$(Str$(pieceSlot))
    EndIf
    Robot 1
    Tool 1
    Call TTT_MotionProfile
    TmReset 11

    m_MotionStage$ = "Lift before transfer"
    P900 = LJM(Here @0 :Z(m_TransferZ), Here, 2)
    Move P900
    WaitPos

    m_MotionStage$ = "Approach source"
    P902 = P(sourcePoint) @0
    P901 = LJM(P902 :Z(m_TransferZ), Here, 2)
    P902 = LJM(P902, P901, 2)
    Move P901
    WaitPos
    m_MotionStage$ = "Descend to source"
    Move P902
    WaitPos
    m_MotionStage$ = "Activate suction"
    TmReset 10
    On 8
    Wait .5

    m_MotionStage$ = "Lift piece"
    P900 = LJM(Here @0 :Z(m_TransferZ), Here, 2)
    Move P900
    WaitPos

    m_MotionStage$ = "Approach target"
    P903 = P(targetPoint) @0
    P901 = LJM(P903 :Z(m_TransferZ), Here, 2)
    P903 = LJM(P903, P901, 2)
    Move P901
    WaitPos
    m_MotionStage$ = "Descend to target"
    Move P903
    WaitPos
    m_MotionStage$ = "Release piece"
    Off 8
    Wait .5
    g_LastPickPlaceSeconds = Tmr(10)
    Print m_PieceName$, " pick-to-place (including waits): ", g_LastPickPlaceSeconds, " s"
    If g_LastPickPlaceSeconds > 6 Then
        Print "Pick-to-place exceeded the 6 s target."
    EndIf

    m_MotionStage$ = "Retract suction cup"
    P900 = LJM(Here @0 :Z(m_TransferZ), Here, 2)
    Move P900
    WaitPos
    g_LastTransferSeconds = Tmr(11)
    Print "Transfer including approach/retract: ", g_LastTransferSeconds, " s"
    m_MotionStage$ = "Transfer completed"
Fend

Function TTT_RunSession
    Integer command, selectedColumn, selectedRow

    OnErr GoTo faultHandler
    Call TTT_ResetGame
    g_Fault = False
    g_ControllerError = 0
    g_Ready = False
    g_Busy = True

    If g_MotionEnabled Then
        Call TTT_InitMotion
    EndIf

    Do
        ' Discard requests received during the previous movement.
        g_Request = 0
        g_Busy = False
        g_Ready = True
        Call TTT_ReadRequest
        g_Ready = False
        g_Busy = True
        command = g_Request
        selectedColumn = g_Column
        selectedRow = g_Row
        g_Request = 0
        g_LastError = 0

        If command = 1 Then
            Call TTT_Play(selectedColumn, selectedRow)
        ElseIf command = 2 Then
            Call TTT_Collect
        ElseIf command = 9 Then
            If g_MoveCount = 0 Then
                Exit Do
            EndIf
            g_LastError = 6
        Else
            g_LastError = 5
        EndIf

        Call TTT_ShowState
    Loop

    g_Request = 0
    g_Ready = False
    g_Busy = False
    If g_MotionEnabled Then
        Call TTT_Park
    EndIf
    Exit Function

faultHandler:
    g_ControllerError = Err
    g_Fault = True
    g_Ready = False
    g_Busy = True
    g_Request = 0
    Print "EPSON ERROR: ", g_ControllerError
    Print "Piece: ", m_PieceName$, " / Stage: ", m_MotionStage$
    Print "Check the piece state before restarting."
    ' Preserve output 8 and board state on a fault; no automatic retry or release.
Fend

Function TTT_ResetGame
    Integer cell

    For cell = 0 To 9
        g_Board(cell) = 0
        g_Origin(cell) = 0
        g_Slot(cell) = 0
    Next cell
    g_Player = 1
    g_Result = 0
    g_MoveCount = 0
    g_UsedX = 0
    g_UsedO = 0
    g_LastError = 0
Fend

Function TTT_ReadRequest
    If m_ConsoleInput Then
        Print "1=Confirm move, 2=Clear board, 9=Exit"
        Print "Turn: ", g_Player, " (1=X, 2=O)"
        Input g_Request
        If g_Request = 1 Then
            Print "Column X (1..3):"
            Input g_Column
            Print "Row Y (1..3):"
            Input g_Row
        EndIf
    Else
        ' Requires a real communication adapter to fill this mailbox.
        Wait g_Request <> 0
    EndIf
Fend

Function TTT_Play(selectedColumn As Integer, selectedRow As Integer)
    Integer cell, pieceSlot, sourcePoint, targetPoint

    If g_Result <> 0 Then
        g_LastError = 3
        Exit Function
    EndIf
    If selectedColumn < 1 Or selectedColumn > 3 Then
        g_LastError = 1
        Exit Function
    EndIf
    If selectedRow < 1 Or selectedRow > 3 Then
        g_LastError = 1
        Exit Function
    EndIf

    cell = (selectedRow - 1) * 3 + selectedColumn
    If g_Board(cell) <> 0 Then
        g_LastError = 2
        Exit Function
    EndIf

    If g_Player = 1 Then
        If g_UsedX >= 5 Then
            g_LastError = 4
            Exit Function
        EndIf
        pieceSlot = g_UsedX + 1
        sourcePoint = 200 + pieceSlot
        targetPoint = 100 + cell
    Else
        If g_UsedO >= 4 Then
            g_LastError = 4
            Exit Function
        EndIf
        pieceSlot = g_UsedO + 1
        sourcePoint = 210 + pieceSlot
        targetPoint = 110 + cell
    EndIf

    Call TTT_Transfer(sourcePoint, targetPoint, g_Player, pieceSlot)

    ' Commit the board only after transfer and retraction finish.
    g_Board(cell) = g_Player
    g_Origin(cell) = sourcePoint
    g_Slot(cell) = pieceSlot
    g_MoveCount = g_MoveCount + 1
    If g_Player = 1 Then
        g_UsedX = g_UsedX + 1
    Else
        g_UsedO = g_UsedO + 1
    EndIf

    g_Result = TTT_CheckResult()
    If g_Result = 0 Then
        g_Player = 3 - g_Player
    EndIf
Fend

Function TTT_Line(a As Integer, b As Integer, c As Integer) As Integer
    TTT_Line = 0
    If g_Board(a) <> 0 Then
        If g_Board(a) = g_Board(b) And g_Board(b) = g_Board(c) Then
            TTT_Line = g_Board(a)
        EndIf
    EndIf
Fend

Function TTT_CheckResult As Integer
    Integer lineIndex, result

    TTT_CheckResult = 0
    For lineIndex = 0 To 2
        result = TTT_Line(3 * lineIndex + 1, 3 * lineIndex + 2, 3 * lineIndex + 3)
        If result <> 0 Then
            TTT_CheckResult = result
            Exit Function
        EndIf
    Next lineIndex
    For lineIndex = 1 To 3
        result = TTT_Line(lineIndex, lineIndex + 3, lineIndex + 6)
        If result <> 0 Then
            TTT_CheckResult = result
            Exit Function
        EndIf
    Next lineIndex
    result = TTT_Line(1, 5, 9)
    If result <> 0 Then
        TTT_CheckResult = result
        Exit Function
    EndIf
    result = TTT_Line(3, 5, 7)
    If result <> 0 Then
        TTT_CheckResult = result
        Exit Function
    EndIf
    If g_MoveCount = 9 Then
        TTT_CheckResult = 3
    EndIf
Fend

Function TTT_Collect
    Integer cell, boardPoint, pieceType

    For cell = 9 To 1 Step -1
        pieceType = g_Board(cell)
        If pieceType <> 0 Then
            If pieceType = 1 Then
                boardPoint = 100 + cell
            Else
                boardPoint = 110 + cell
            EndIf
            Call TTT_Transfer(boardPoint, g_Origin(cell), pieceType, g_Slot(cell))
            g_Board(cell) = 0
            g_Origin(cell) = 0
            g_Slot(cell) = 0
        EndIf
    Next cell
    Call TTT_ResetGame
Fend

Function TTT_ShowState
    Print "Board: 0=empty, 1=X, 2=O"
    Print g_Board(1), " ", g_Board(2), " ", g_Board(3)
    Print g_Board(4), " ", g_Board(5), " ", g_Board(6)
    Print g_Board(7), " ", g_Board(8), " ", g_Board(9)
    Print "Error: ", g_LastError
    If g_Result = 1 Then
        Print "X wins. Clear the board for a new game."
    ElseIf g_Result = 2 Then
        Print "O wins. Clear the board for a new game."
    ElseIf g_Result = 3 Then
        Print "Draw. Clear the board for a new game."
    Else
        Print "Next turn: ", g_Player
    EndIf
Fend

Function TTT_HMI_Run(mode As Integer)
    OnErr GoTo hmiFault
    Call TTT_Configure
    m_ConsoleInput = False
    g_HMIMode = mode
    g_HMIMessage$ = ""

    If mode = 2 Then
        If Not TTT_LoadTaughtSetup() Then
            g_HMIMessage$ = "Check taught points and Locals in the Run Window."
            g_Ready = False
            g_Busy = False
            g_HMIActive = False
            Exit Function
        EndIf
        If Not TTT_AtStandby() Then
            g_HMIMessage$ = "Position the empty robot at taught P100 before starting."
            g_Ready = False
            g_Busy = False
            g_HMIActive = False
            Exit Function
        EndIf
        g_MotionEnabled = True
    ElseIf mode <> 1 Then
        g_HMIMessage$ = "Invalid HMI mode."
        g_Ready = False
        g_Busy = False
        g_HMIActive = False
        Exit Function
    EndIf

    Call TTT_RunSession
    g_HMIActive = False
    If g_Fault Then
        g_HMIMessage$ = "Error: check the pieces and motion stage in the Run Window."
    Else
        g_HMIMessage$ = "Session ended. Board empty."
    EndIf
    Exit Function
hmiFault:
    g_ControllerError = Err
    g_Fault = True
    g_Ready = False
    g_Busy = True
    g_Request = 0
    g_HMIActive = False
    g_HMIMessage$ = "Startup error. Check the Run Window."
    Print "HMI STARTUP ERROR: ", g_ControllerError
    Print "Piece: ", m_PieceName$, " / Stage: ", m_MotionStage$
Fend
