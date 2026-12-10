' PICK AND PLACE HMI - Epson RC+ 7.5.4 R1 / RC700.
' main = communication/logic only; PP_HMI_Check = one of each at reduced speed;
' PP_HMI_Run = the full uploaded sequence and original motion profile.
' HMI protocol derived from Stacking; different signature, version and ranges.
' Task 1 = service; task 2 = cycle. Timer 12 = link; timer 0 = elapsed cycle.

#define PPSTATE_READY 1
#define PPSTATE_RUN 2
#define PPSTATE_PAUSED 3
#define PPSTATE_COMPLETE 4
#define PPSTATE_RECOVERY 5
#define PPSTATE_NEEDS_RESET 6
#define PPSTATE_PAUSING 7

Global Preserve Integer g_PPHmiRecoveryV3
Integer ppState, ppPhysical, ppProfile, ppLinked, ppEcho
Integer ppArm, ppPermit, ppFinished, ppClock
Integer ppTokenDone, ppBlockDone, ppStage, ppCheck
Integer ppError, ppResult, ppAck
Long ppTicks

Integer PP_Stock, PP_PerType
Integer Tokens, Blocks
Double TokenHeight, BlockHeight, PP_CycleSeconds

Function main
    PP_HMI_Service(0, 0)
Fend

Function PP_HMI_Check
    ' Run the TOP token then TOP block, using the reduced commissioning profile.
    PP_HMI_Service(1, 1)
Fend

Function PP_HMI_Run
    ' Production: original high-power profile from LocalAndToolsll(2).
    PP_HMI_Service(1, 0)
Fend

Function PP_HMI_Service(ByVal physical As Integer, ByVal oneOfEach As Integer)
    Integer lastBeat, beat, lastCmd, cmd, action, linkBefore, initialized
    If MyTask <> 1 Then
        Print "Start this service as normal task 1. Task 2 is reserved."
        Exit Function
    EndIf
    If TaskState(2) <> 0 Then
        Print "Task 2 is occupied. Stop the other application first."
        Exit Function
    EndIf

    OnErr GoTo PPServiceError
    PP_Stock = 3
    PP_PerType = PP_Stock
    If oneOfEach = 1 Then PP_PerType = 1
    ppPhysical = physical
    ppProfile = oneOfEach
    ppState = PPSTATE_NEEDS_RESET
    If ppPhysical = 1 And g_PPHmiRecoveryV3 = 1 Then ppState = PPSTATE_RECOVERY
    ppLinked = 0
    ppEcho = 0
    ppArm = 0
    ppPermit = 0
    ppFinished = 0
    ppClock = 0
    ppTokenDone = 0
    ppBlockDone = 0
    ppStage = 0
    ppCheck = 0
    ppError = 0
    ppResult = 0
    ppAck = 0
    ppTicks = 0
    lastCmd = InW(32)
    lastBeat = InW(33)
    initialized = 0
    TmReset 12
    PP_HMI_Publish()
    Print "Pick and Place HMI ready; physical = ", ppPhysical, "; loaded per type = ", PP_Stock
    Print "No cycle started. HMI RESET then START."

    Do
        linkBefore = ppLinked
        If Tmr(12) > 2.5 Then
            linkBefore = 0
            ppLinked = 0
            ppEcho = 0
            PP_HMI_Monitor()
        EndIf
        beat = InW(33)
        If beat <> lastBeat Then
            lastBeat = beat
            If beat >= 17001 And beat <= 17999 Then
                TmReset 12
                ppEcho = beat
                ppLinked = 1
            EndIf
        EndIf
        If Tmr(12) > 2.5 Then
            ppLinked = 0
            ppEcho = 0
        EndIf

        PP_HMI_Monitor()
        cmd = InW(32)
        If initialized = 0 Or ppLinked = 0 Or linkBefore = 0 Then
            ' Baseline on startup/reconnect: never replay an old command.
            lastCmd = cmd
        ElseIf cmd <> lastCmd Then
            lastCmd = cmd
            If cmd >= 18011 And cmd <= 27994 Then
                action = cmd Mod 10
                If action >= 1 And action <= 4 Then
                    PP_HMI_Command(action)
                    ppAck = cmd
                EndIf
            EndIf
        EndIf
        PP_HMI_Publish()
        initialized = 1
        ' Service polling only; original valve dwell remains in the motion task.
        Wait .2
    Loop
    Exit Function
PPServiceError:
    ppError = Err
    ppArm = 0
    ppPermit = 0
    ppClock = 0
    ppState = PPSTATE_RECOVERY
    If TaskState(2) <> 0 Then Quit 2
    Print "Pick and Place HMI service stopped; Epson error = ", ppError
    Print "Recover the cell, correct the error, then restart main."
Fend

Function PP_HMI_Monitor
    Integer taskStatus, gate
    taskStatus = TaskState(2)
    If ppState = PPSTATE_RUN Or ppState = PPSTATE_PAUSING Or ppState = PPSTATE_PAUSED Then
        If ppLinked = 0 Then
            PP_HMI_Cancel(4)
        ElseIf taskStatus = 0 Then
            If ppFinished = 1 And ppError = 0 Then
                If ppPhysical = 1 Then g_PPHmiRecoveryV3 = 0
                ppState = PPSTATE_COMPLETE
            Else
                PP_HMI_Cancel(9)
            EndIf
        ElseIf taskStatus = 5 Then
            PP_HMI_Cancel(9)
        ElseIf taskStatus = 4 Or PauseOn Then
            PP_HMI_Cancel(8)
        Else
            gate = PP_HMI_Interlocks(0)
            If gate <> 0 Then
                PP_HMI_Cancel(gate)
            ElseIf taskStatus = 3 And ppState = PPSTATE_PAUSING Then
                ppState = PPSTATE_PAUSED
            ElseIf taskStatus = 3 And ppState = PPSTATE_RUN Then
                ' A halt from outside the HMI also needs an explicit Resume.
                ppState = PPSTATE_PAUSED
            EndIf
        EndIf
    ElseIf ppLinked = 0 And ppState = PPSTATE_READY Then
        ppState = PPSTATE_NEEDS_RESET
    EndIf
Fend

Function PP_HMI_Command(ByVal action As Integer)
    Integer gate
    ppResult = 2
    Select action
        Case 1
            If ppState = PPSTATE_READY And TaskState(2) = 0 Then
                gate = PP_HMI_Interlocks(1)
                If gate = 0 Then gate = PP_HMI_StartCheck(0)
                If gate <> 0 Then
                    ppResult = gate
                    ppState = PPSTATE_NEEDS_RESET
                    Exit Function
                EndIf
                ppArm = 1
                ppFinished = 0
                ppError = 0
                ppTicks = 0
                ppStage = 0
                ppState = PPSTATE_RUN
                If ppPhysical = 1 Then g_PPHmiRecoveryV3 = 1
                Xqt 2, PP_HMI_Cycle
                ppResult = 1
            ElseIf ppState = PPSTATE_PAUSED And TaskState(2) = 3 Then
                gate = PP_HMI_Interlocks(1)
                If gate = 0 Then
                    Resume 2
                    ppState = PPSTATE_RUN
                    ppResult = 1
                Else
                    PP_HMI_Cancel(gate)
                EndIf
            EndIf
        Case 2
            If ppState = PPSTATE_RUN And TaskState(2) <> 0 Then
                ppState = PPSTATE_PAUSING
                Halt 2
                ppResult = 1
            EndIf
        Case 3
            ' STOP always disarms, including when received beside START.
            PP_HMI_Cancel(1)
        Case 4
            If ppState = PPSTATE_NEEDS_RESET Or ppState = PPSTATE_RECOVERY Or ppState = PPSTATE_COMPLETE Or ppState = PPSTATE_READY Then
                If TaskState(2) <> 0 Then Exit Function
                gate = PP_HMI_StartCheck(1)
                If gate <> 0 Then
                    ppResult = gate
                    Exit Function
                EndIf
                ppArm = 0
                ppPermit = 0
                ppFinished = 0
                ppClock = 0
                ppTokenDone = 0
                ppBlockDone = 0
                ppStage = 0
                ppTicks = 0
                ppError = 0
                If ppPhysical = 1 Then g_PPHmiRecoveryV3 = 0
                ppState = PPSTATE_READY
                ppResult = 1
            EndIf
    Send
Fend

Function PP_HMI_Cancel(ByVal reason As Integer)
    If ppClock = 1 Then
        PP_CycleSeconds = Tmr(0)
        ppTicks = Fix(PP_CycleSeconds * 10)
        If ppTicks > 32767 Then ppTicks = 32767
    EndIf
    ppArm = 0
    ppPermit = 0
    ppClock = 0
    ppState = PPSTATE_RECOVERY
    ppResult = reason
    If TaskState(2) <> 0 Then Quit 2
    ' No motion, Motor Off, Reset, or vacuum write during cancel/rearm.
Fend

Function PP_HMI_Interlocks(ByVal needMotor As Integer) As Integer
    PP_HMI_Interlocks = 0
    If ppPhysical = 0 Then Exit Function
    Robot 1
    If ErrorOn Or EStopOn Or SafetyOn Or TeachOn Or PauseOn Then
        PP_HMI_Interlocks = 8
    ElseIf needMotor = 1 And Motor = Off Then
        PP_HMI_Interlocks = 5
    EndIf
Fend

Function PP_HMI_StartCheck(ByVal fullCheck As Integer) As Integer
    Integer gate, j
    OnErr GoTo PPCheckError
    ppCheck = 0
    gate = PP_HMI_Interlocks(0)
    PP_HMI_StartCheck = gate
    If gate <> 0 Then Exit Function
    If ppPhysical = 0 Then
        PP_HMI_StartCheck = 0
        Exit Function
    EndIf
    Robot 1
    Tool 1
    If OPort(8) Then
        PP_HMI_StartCheck = 7
        Print "RESET/START refused: vacuum output 8 is ON. Recover the part first."
        Exit Function
    EndIf
    ppCheck = 900
    If Not TargetOK(Retract_Safe @0) Then
        PP_HMI_StartCheck = 10
        Exit Function
    EndIf
    If g_PPHmiRecoveryV3 = 1 Then
        ' Interrupted physical cycle: require manual recovery to P7 before Reset.
        For j = 1 To 6
            ppCheck = 900 + j
            If Abs(Agl(j) - PAgl(Retract_Safe @0, j)) > 0.5 Then
                Print "Recovery: joint ", j, " differs from Retract_Safe (P7)."
                PP_HMI_StartCheck = 6
                Exit Function
            EndIf
        Next j
    Else
        ' Ordinary start: no exact P7 pose requirement. Keep the tool above the
        ' taught transfer height; this check does NOT validate the Go path.
        ppCheck = 907
        If CZ(Here @0) < CZ(Retract_Safe @0) - 0.5 Then
            Print "RESET/START refused: tool is below the P7 transfer height."
            PP_HMI_StartCheck = 6
            Exit Function
        EndIf
    EndIf
    If fullCheck = 1 Then
        If Not PP_Targets() Then
            PP_HMI_StartCheck = 10
            Exit Function
        EndIf
    EndIf
    ppCheck = 0
    Exit Function
PPCheckError:
    ppError = Err
    Print "Setup conversion/check failed at diagnostic ", ppCheck, "; Epson error ", ppError
    PP_HMI_StartCheck = 14
Fend

Function PP_HMI_Cycle
    Integer i
    OnErr GoTo PPCycleError
    If MyTask <> 2 Or ppArm <> 1 Or TaskState(1) = 0 Then Exit Function
    ppArm = 0
    TmReset 0
    ppClock = 1
    If ppPhysical = 0 Then
        For i = 1 To PP_PerType
            ppStage = 40
            Wait .5
            ppStage = 55
            Wait .5
            ppStage = 50
            Wait .5
            ppTokenDone = i
        Next i
        For i = 1 To PP_PerType
            ppStage = 20
            Wait .5
            ppStage = 35
            Wait .5
            ppStage = 30
            Wait .5
            ppBlockDone = i
        Next i
        ppStage = 60
    Else
        ppPermit = 1
        PP_MotionCycle()
    EndIf
    PP_CycleSeconds = Tmr(0)
    ppTicks = Fix(PP_CycleSeconds * 10)
        If ppTicks > 32767 Then ppTicks = 32767
    ppClock = 0
    ppFinished = 1
    Exit Function
PPCycleError:
    ppError = Err
    PP_CycleSeconds = Tmr(0)
    ppTicks = Fix(PP_CycleSeconds * 10)
        If ppTicks > 32767 Then ppTicks = 32767
    ppClock = 0
    ppPermit = 0
    ppFinished = 0
    Print "Pick and Place fault at stage ", ppStage, "; Epson error ", ppError
Fend

Function PP_HMI_Publish
    If ppClock = 1 Then
        ppTicks = Fix(Tmr(0) * 10)
        If ppTicks > 32767 Then ppTicks = 32767
    EndIf
    OutW 32, 16421
    OutW 33, 210
    OutW 34, ppState
    OutW 36, ppResult
    OutW 37, ppEcho
    OutW 38, ppTokenDone
    OutW 39, ppBlockDone
    OutW 40, ppError
    OutW 41, ppPhysical
    OutW 42, PP_Stock
    OutW 43, ppTokenDone + ppBlockDone
    OutW 44, ppStage
    OutW 45, ppTicks
    OutW 46, PP_PerType
    OutW 47, ppCheck
    ' Ack is written last. Controller validation is authoritative.
    OutW 35, ppAck
Fend


Function PP_MotionCycle
    Integer TokenID, BlockID, lastIndex
    If MyTask <> 2 Or ppPhysical <> 1 Or ppPermit <> 1 Then Exit Function
    ppPermit = 0
    Robot 1
    Tool 1
    If ppProfile = 0 Then
        Power High
        Speed 50
        Accel 50, 50
        SpeedS 500
        AccelS 5000
    Else
        Power Low
        Speed 10
        Accel 10, 10
        SpeedS 25
        AccelS 250, 250
    EndIf
    Tokens = PP_Stock - 1
    Blocks = PP_Stock - 1
    TokenHeight = 6.0
    BlockHeight = 6.0
    lastIndex = PP_Stock - PP_PerType
    ppStage = 10

Go Retract_Safe

For TokenID = Tokens To lastIndex Step -1
	ppStage = 40
	Pick_Infeed_Token()
	ppStage = 55
	Alignment_Token()
	ppStage = 50
	Place_Tray_Token()
	ppTokenDone = ppTokenDone + 1
Next TokenID


For BlockID = Blocks To lastIndex Step -1
	ppStage = 20
	Pick_Infeed_Block()
	ppStage = 35
	Alignment_Block()
	ppStage = 30
	Place_Tray_Block()
	ppBlockDone = ppBlockDone + 1
Next BlockID

ppStage = 60
Go Retract_Safe

Fend

Function Pick_Infeed_Token
	'Pick Token from Infeed
	Print "Picking Token from Infeed. Token ID = ", Tokens
	Go Infeed_Token +Z(50 + (Tokens * TokenHeight)) /1 CP
	Move Infeed_Token +Z(Tokens * TokenHeight) /1
	On 8
	Wait .01
	Move Infeed_Token +X(-1) +Z(60 + (Tokens * TokenHeight)) /1 CP
	'Tokens = Tokens - 1
Fend


Function Pick_Infeed_Block
	'Pick Block from Infeed
	Print "Picking Block from Infeed. Block ID = ", Blocks
	Go Infeed_Block +Z(50 + (Blocks * BlockHeight)) CP
	Move Infeed_Block +Z(Blocks * BlockHeight)
	On 8
	Wait .01
	Move Infeed_Block +X(-1) +Y(1) +Z(60 + (Blocks * BlockHeight)) CP
	'Blocks = Blocks - 1
Fend


Function Alignment_Token
	'Alignment Token
	Print "Aligning Token. Token ID = ", Tokens
	Go Align_Token +Z(20) /2 CP
	Move Align_Token /2
	Off 8
	Move Align_Token -Y(5) /2
	Move Align_Token -Y(5) +Z(5) /2 CP
	Go Align_Token +Z(5) /2 CP
	Move Align_Token
	On 8
	Wait .01
	Move Align_Token +Z(20) /2 CP
Fend


Function Alignment_Block
	'Alignment Block
	Print "Aligning Block. Block ID = ", Blocks
	Go Align_Block +Z(20)
	Move Align_Block
	Off 8
	Move Align_Block +Y(-5)
	Move Align_Block +Y(-5) +Z(5)
	Go Align_Block +Z(2) +Y(-1)
	Move Align_Block -X(6.5) +Y(-1) CP
	Move Align_Block -X(6.5) +Y(-1) +Z(5)
	Go Align_Block +Z(5) CP
	Move Align_Block
	On 8
	Wait .01
	Move Align_Block +Z(20) CP
Fend


Function Place_Tray_Token
	'Tray Token
	Print "Placing Token in Tray. Tray Position ID = ", Tokens
	Go Tray_Token +X(-.05 * Tokens) +Y(-30. * Tokens) +Z(20) CP
	Move Tray_Token +X(-.05 * Tokens) +Y(-30. * Tokens) -Z(4)
	Off 8
	Wait .05
	Move Tray_Token +X(-.05 * Tokens) +Y(-30. * Tokens) +Z(50) CP
	Tokens = Tokens - 1
Fend


Function Place_Tray_Block
	'Tray Block
	Print "Placing Block in Tray. Block Position ID = ", Blocks
	Move Tray_Block +X(-.05 * Blocks) +Y(-30. * Blocks) +Z(20)
	Move Tray_Block +X(-.05 * Blocks) +Y(-30. * Blocks)
	Off 8
	Wait .05
	Move Tray_Block +X(-.05 * Blocks) +Y(-30. * Blocks) +Z(50) CP
	Blocks = Blocks - 1
Fend

' Destination-only check; does not verify paths or collision clearance.
Function PP_Targets As Boolean
    Integer k
    PP_Targets = False
    ppCheck = 900
    If Not TargetOK(Retract_Safe @0) Then Exit Function
    TokenHeight = 6.0
    BlockHeight = 6.0
    For k = PP_Stock - PP_PerType To PP_Stock - 1
        Tokens = k
        Blocks = k
        ppCheck = 103 + k
        If Not TargetOK(Infeed_Token /1 +Z(50 + (Tokens * TokenHeight))) Then
            Print "Unreachable setup target ", ppCheck, ": Infeed_Token /1 +Z(50 + (Tokens * TokenHeight))"
            Exit Function
        EndIf
        ppCheck = 106 + k
        If Not TargetOK(Infeed_Token /1 +Z(Tokens * TokenHeight)) Then
            Print "Unreachable setup target ", ppCheck, ": Infeed_Token /1 +Z(Tokens * TokenHeight)"
            Exit Function
        EndIf
        ppCheck = 109 + k
        If Not TargetOK(Infeed_Token /1 +X(-1) +Z(60 + (Tokens * TokenHeight))) Then
            Print "Unreachable setup target ", ppCheck, ": Infeed_Token /1 +X(-1) +Z(60 + (Tokens * TokenHeight))"
            Exit Function
        EndIf
        ppCheck = 403 + k
        If Not TargetOK(Infeed_Block +Z(50 + (Blocks * BlockHeight))) Then
            Print "Unreachable setup target ", ppCheck, ": Infeed_Block +Z(50 + (Blocks * BlockHeight))"
            Exit Function
        EndIf
        ppCheck = 406 + k
        If Not TargetOK(Infeed_Block +Z(Blocks * BlockHeight)) Then
            Print "Unreachable setup target ", ppCheck, ": Infeed_Block +Z(Blocks * BlockHeight)"
            Exit Function
        EndIf
        ppCheck = 409 + k
        If Not TargetOK(Infeed_Block +X(-1) +Y(1) +Z(60 + (Blocks * BlockHeight))) Then
            Print "Unreachable setup target ", ppCheck, ": Infeed_Block +X(-1) +Y(1) +Z(60 + (Blocks * BlockHeight))"
            Exit Function
        EndIf
        ppCheck = 203 + k
        If Not TargetOK(Align_Token /2 +Z(20)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Token /2 +Z(20)"
            Exit Function
        EndIf
        ppCheck = 206 + k
        If Not TargetOK(Align_Token /2) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Token /2"
            Exit Function
        EndIf
        ppCheck = 209 + k
        If Not TargetOK(Align_Token /2 -Y(5)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Token /2 -Y(5)"
            Exit Function
        EndIf
        ppCheck = 212 + k
        If Not TargetOK(Align_Token /2 -Y(5) +Z(5)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Token /2 -Y(5) +Z(5)"
            Exit Function
        EndIf
        ppCheck = 215 + k
        If Not TargetOK(Align_Token /2 +Z(5)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Token /2 +Z(5)"
            Exit Function
        EndIf
        ppCheck = 218 + k
        If Not TargetOK(Align_Token) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Token"
            Exit Function
        EndIf
        ppCheck = 221 + k
        If Not TargetOK(Align_Token /2 +Z(20)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Token /2 +Z(20)"
            Exit Function
        EndIf
        ppCheck = 503 + k
        If Not TargetOK(Align_Block +Z(20)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Block +Z(20)"
            Exit Function
        EndIf
        ppCheck = 506 + k
        If Not TargetOK(Align_Block) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Block"
            Exit Function
        EndIf
        ppCheck = 509 + k
        If Not TargetOK(Align_Block +Y(-5)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Block +Y(-5)"
            Exit Function
        EndIf
        ppCheck = 512 + k
        If Not TargetOK(Align_Block +Y(-5) +Z(5)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Block +Y(-5) +Z(5)"
            Exit Function
        EndIf
        ppCheck = 515 + k
        If Not TargetOK(Align_Block +Z(2) +Y(-1)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Block +Z(2) +Y(-1)"
            Exit Function
        EndIf
        ppCheck = 518 + k
        If Not TargetOK(Align_Block -X(6.5) +Y(-1)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Block -X(6.5) +Y(-1)"
            Exit Function
        EndIf
        ppCheck = 521 + k
        If Not TargetOK(Align_Block -X(6.5) +Y(-1) +Z(5)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Block -X(6.5) +Y(-1) +Z(5)"
            Exit Function
        EndIf
        ppCheck = 524 + k
        If Not TargetOK(Align_Block +Z(5)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Block +Z(5)"
            Exit Function
        EndIf
        ppCheck = 527 + k
        If Not TargetOK(Align_Block) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Block"
            Exit Function
        EndIf
        ppCheck = 530 + k
        If Not TargetOK(Align_Block +Z(20)) Then
            Print "Unreachable setup target ", ppCheck, ": Align_Block +Z(20)"
            Exit Function
        EndIf
        ppCheck = 303 + k
        If Not TargetOK(Tray_Token +X(-.05 * Tokens) +Y(-30. * Tokens) +Z(20)) Then
            Print "Unreachable setup target ", ppCheck, ": Tray_Token +X(-.05 * Tokens) +Y(-30. * Tokens) +Z(20)"
            Exit Function
        EndIf
        ppCheck = 306 + k
        If Not TargetOK(Tray_Token +X(-.05 * Tokens) +Y(-30. * Tokens) -Z(4)) Then
            Print "Unreachable setup target ", ppCheck, ": Tray_Token +X(-.05 * Tokens) +Y(-30. * Tokens) -Z(4)"
            Exit Function
        EndIf
        ppCheck = 309 + k
        If Not TargetOK(Tray_Token +X(-.05 * Tokens) +Y(-30. * Tokens) +Z(50)) Then
            Print "Unreachable setup target ", ppCheck, ": Tray_Token +X(-.05 * Tokens) +Y(-30. * Tokens) +Z(50)"
            Exit Function
        EndIf
        ppCheck = 603 + k
        If Not TargetOK(Tray_Block +X(-.05 * Blocks) +Y(-30. * Blocks) +Z(20)) Then
            Print "Unreachable setup target ", ppCheck, ": Tray_Block +X(-.05 * Blocks) +Y(-30. * Blocks) +Z(20)"
            Exit Function
        EndIf
        ppCheck = 606 + k
        If Not TargetOK(Tray_Block +X(-.05 * Blocks) +Y(-30. * Blocks)) Then
            Print "Unreachable setup target ", ppCheck, ": Tray_Block +X(-.05 * Blocks) +Y(-30. * Blocks)"
            Exit Function
        EndIf
        ppCheck = 609 + k
        If Not TargetOK(Tray_Block +X(-.05 * Blocks) +Y(-30. * Blocks) +Z(50)) Then
            Print "Unreachable setup target ", ppCheck, ": Tray_Block +X(-.05 * Blocks) +Y(-30. * Blocks) +Z(50)"
            Exit Function
        EndIf
    Next k
    ppCheck = 0
    PP_Targets = True
Fend
