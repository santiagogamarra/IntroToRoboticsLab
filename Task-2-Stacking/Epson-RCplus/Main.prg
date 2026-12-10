' STACKING HMI - RC700 / Epson RC+ 7.5.4 R1 / SPEL+
' main: physical service, no motion until RESET then START from HMI.
' STK_HMI_Test: communication/logic test; no motors, motion, or vacuum writes.
' Task 1 = service; task 2 = cycle. Timer 12 = heartbeat; timer 0 = cycle.
' Physical geometry, stock, profiles and vacuum output come from 2ndTask.zip.
' All Local and Tool definitions must still match the physical controller.

#define SH_READY 1
#define SH_RUN 2
#define SH_PAUSED 3
#define SH_COMPLETE 4
#define SH_RECOVERY 5
#define SH_NEEDS_RESET 6
#define SH_PAUSING 7

Integer shState, shPhysical, shLimit, shLinked, shEcho
Integer shArm, shPermit, shFinished, shClock
Integer shTokenDone, shBlockDone, shStage, shCheck
Integer shError, shResult, shAck
Long shTicks

Integer STK_Pairs, STK_RunPairs, STK_Pair
Integer STK_TokensLeft, STK_BlocksLeft
Double STK_TokenHeight, STK_BlockHeight, STK_Pitch, STK_Offset
Double STK_TransferZ, STK_RequiredZ, STK_MaxHeight
Double STK_Clearance, STK_Approach, STK_TravelSpeed, STK_SeatSpeed
Double STK_PickSpeed, STK_PickAccel, STK_TravelAccel, STK_ContactAccel
Double STK_DepartSpeed, STK_CycleSeconds

Function main
    STK_HMI_Service(1, 0)
Fend

Function STK_Main
    STK_HMI_Service(1, 0)
Fend

Function STK_HMI_Test
    STK_HMI_Service(0, 0)
Fend

Function STK_InfeedPairTest
    ' Actual loaded stock remains STK_Pairs; only the TOP pair is processed.
    STK_HMI_Service(1, 1)
Fend

Function STK_HMI_Service(ByVal physical As Integer, ByVal pairLimit As Integer)
    Integer lastBeat, beat, lastCmd, cmd, action, linkBefore, initialized
    OnErr GoTo SHServiceError
    If MyTask <> 1 Then
        Print "Start this service as normal task 1. Task 2 is reserved."
        Exit Function
    EndIf
    If TaskState(2) <> 0 Then
        Print "Task 2 is occupied. Stop the other application first."
        Exit Function
    EndIf

    STK_Config()
    STK_RunPairs = STK_Pairs
    If pairLimit = 1 Then STK_RunPairs = 1
    shPhysical = physical
    shLimit = pairLimit
    shState = SH_NEEDS_RESET
    shLinked = 0
    shEcho = 0
    shArm = 0
    shPermit = 0
    shFinished = 0
    shClock = 0
    shTokenDone = 0
    shBlockDone = 0
    shStage = 0
    shCheck = 0
    shError = 0
    shResult = 0
    shAck = 0
    shTicks = 0
    lastCmd = InW(32)
    lastBeat = InW(33)
    initialized = 0
    TmReset 12
    STK_HMI_Publish()
    Print "Stacking HMI ready; physical = ", shPhysical, "; loaded pairs = ", STK_Pairs
    Print "No cycle started. HMI RESET then START."

    Do
        linkBefore = shLinked
        If Tmr(12) > 2.5 Then
            linkBefore = 0
            shLinked = 0
            shEcho = 0
            STK_HMI_Monitor()
        EndIf
        beat = InW(33)
        If beat <> lastBeat Then
            lastBeat = beat
            If beat >= 12001 And beat <= 12999 Then
                TmReset 12
                shEcho = beat
                shLinked = 1
            EndIf
        EndIf
        If Tmr(12) > 2.5 Then
            shLinked = 0
            shEcho = 0
        EndIf

        STK_HMI_Monitor()
        cmd = InW(32)
        If initialized = 0 Or shLinked = 0 Or linkBefore = 0 Then
            ' Baseline on startup/reconnect: never replay an old command.
            lastCmd = cmd
        ElseIf cmd <> lastCmd Then
            lastCmd = cmd
            If cmd >= 28011 And cmd <= 31994 Then
                action = cmd Mod 10
                If action >= 1 And action <= 4 Then
                    STK_HMI_Command(action)
                    shAck = cmd
                EndIf
            EndIf
        EndIf
        STK_HMI_Publish()
        initialized = 1
        ' Service pacing only. Physical pick/place has no timed dwell.
        Wait .2
    Loop
    Exit Function
SHServiceError:
    shError = Err
    shArm = 0
    shPermit = 0
    shClock = 0
    shState = SH_RECOVERY
    If TaskState(2) <> 0 Then Quit 2
    Print "Stacking HMI service stopped; Epson error = ", shError
    Print "Recover the cell, correct the error, then restart main."
Fend

Function STK_HMI_Monitor
    Integer taskStatus, gate
    taskStatus = TaskState(2)
    If shState = SH_RUN Or shState = SH_PAUSING Or shState = SH_PAUSED Then
        If shLinked = 0 Then
            STK_HMI_Cancel(4)
        ElseIf taskStatus = 0 Then
            If shFinished = 1 And shError = 0 Then
                shState = SH_COMPLETE
            Else
                STK_HMI_Cancel(9)
            EndIf
        ElseIf taskStatus = 5 Then
            STK_HMI_Cancel(9)
        ElseIf taskStatus = 4 Or PauseOn Then
            STK_HMI_Cancel(8)
        Else
            gate = STK_HMI_Interlocks(0)
            If gate <> 0 Then
                STK_HMI_Cancel(gate)
            ElseIf taskStatus = 3 And shState = SH_PAUSING Then
                shState = SH_PAUSED
            ElseIf taskStatus = 3 And shState = SH_RUN Then
                ' A halt from outside the HMI also needs an explicit Resume.
                shState = SH_PAUSED
            EndIf
        EndIf
    ElseIf shLinked = 0 And shState = SH_READY Then
        shState = SH_NEEDS_RESET
    EndIf
Fend

Function STK_HMI_Command(ByVal action As Integer)
    Integer gate
    shResult = 2
    Select action
        Case 1
            If shState = SH_READY And TaskState(2) = 0 Then
                gate = STK_HMI_StartCheck()
                If gate <> 0 Then
                    shResult = gate
                    shState = SH_NEEDS_RESET
                    Exit Function
                EndIf
                shArm = 1
                shFinished = 0
                shError = 0
                shTicks = 0
                shStage = 0
                shState = SH_RUN
                Xqt 2, STK_HMI_Cycle
                shResult = 1
            ElseIf shState = SH_PAUSED And TaskState(2) = 3 Then
                gate = STK_HMI_Interlocks(1)
                If gate = 0 Then
                    Resume 2
                    shState = SH_RUN
                    shResult = 1
                Else
                    STK_HMI_Cancel(gate)
                EndIf
            EndIf
        Case 2
            If shState = SH_RUN And TaskState(2) <> 0 Then
                shState = SH_PAUSING
                Halt 2
                shResult = 1
            EndIf
        Case 3
            ' STOP always disarms, including when received beside START.
            STK_HMI_Cancel(1)
        Case 4
            If shState = SH_NEEDS_RESET Or shState = SH_RECOVERY Or shState = SH_COMPLETE Or shState = SH_READY Then
                If TaskState(2) <> 0 Then Exit Function
                gate = STK_HMI_StartCheck()
                If gate <> 0 Then
                    shResult = gate
                    Exit Function
                EndIf
                shArm = 0
                shPermit = 0
                shFinished = 0
                shClock = 0
                shTokenDone = 0
                shBlockDone = 0
                shStage = 0
                shTicks = 0
                shError = 0
                shState = SH_READY
                shResult = 1
            EndIf
    Send
Fend

Function STK_HMI_Cancel(ByVal reason As Integer)
    If shClock = 1 Then
        STK_CycleSeconds = Tmr(0)
        shTicks = Fix(STK_CycleSeconds * 10)
        If shTicks > 32767 Then shTicks = 32767
    EndIf
    shArm = 0
    shPermit = 0
    shClock = 0
    shState = SH_RECOVERY
    shResult = reason
    If TaskState(2) <> 0 Then Quit 2
    ' No motion, Motor Off, Reset, or vacuum write during cancel/rearm.
Fend

Function STK_HMI_Interlocks(ByVal needMotor As Integer) As Integer
    STK_HMI_Interlocks = 0
    If shPhysical = 0 Then Exit Function
    Robot 1
    If ErrorOn Or EStopOn Or SafetyOn Or TeachOn Or PauseOn Then
        STK_HMI_Interlocks = 8
    ElseIf needMotor = 1 And Motor = Off Then
        STK_HMI_Interlocks = 5
    EndIf
Fend

Function STK_HMI_StartCheck As Integer
    Integer gate, j
    OnErr GoTo SHCheckError
    shCheck = 0
    gate = STK_HMI_Interlocks(0)
    STK_HMI_StartCheck = gate
    If gate <> 0 Then Exit Function
    If shPhysical = 0 Then
        STK_HMI_StartCheck = 0
        Exit Function
    EndIf
    Robot 1
    Tool 1
    If OPort(8) Then
        STK_HMI_StartCheck = 7
        Print "RESET/START refused: vacuum output 8 is ON. Recover the part first."
        Exit Function
    EndIf
    gate = STK_Prepare()
    STK_HMI_StartCheck = gate
    If gate <> 0 Then Exit Function
    shCheck = 900
    If Not TargetOK(Retract_Safe @0) Then
        STK_HMI_StartCheck = 10
        Exit Function
    EndIf
    For j = 1 To 6
        shCheck = 900 + j
        If Abs(Agl(j) - PAgl(Retract_Safe @0, j)) > 0.5 Then
            Print "RESET/START refused: joint ", j, " differs from Retract_Safe (P7)."
            Print "Position the EMPTY tool at the taught Retract_Safe first."
            STK_HMI_StartCheck = 6
            Exit Function
        EndIf
    Next j
    shCheck = 0
    Exit Function
SHCheckError:
    shError = Err
    Print "Setup conversion/check failed at diagnostic ", shCheck, "; Epson error ", shError
    STK_HMI_StartCheck = 14
Fend

Function STK_HMI_Cycle
    Integer i
    OnErr GoTo SHCycleError
    If MyTask <> 2 Or shArm <> 1 Or TaskState(1) = 0 Then Exit Function
    shArm = 0
    TmReset 0
    shClock = 1
    If shPhysical = 0 Then
        For i = 1 To STK_RunPairs
            shStage = 20
            Wait .5
            shBlockDone = i
            shStage = 40
            Wait .5
            shTokenDone = i
        Next i
        shStage = 60
    Else
        shPermit = 1
        STK_RunCycle()
    EndIf
    STK_CycleSeconds = Tmr(0)
    shTicks = Fix(STK_CycleSeconds * 10)
        If shTicks > 32767 Then shTicks = 32767
    shClock = 0
    shFinished = 1
    Exit Function
SHCycleError:
    shError = Err
    STK_CycleSeconds = Tmr(0)
    shTicks = Fix(STK_CycleSeconds * 10)
        If shTicks > 32767 Then shTicks = 32767
    shClock = 0
    shPermit = 0
    shFinished = 0
    Print "Stacking fault at stage ", shStage, "; Epson error ", shError
Fend

Function STK_HMI_Publish
    If shClock = 1 Then
        shTicks = Fix(Tmr(0) * 10)
        If shTicks > 32767 Then shTicks = 32767
    EndIf
    OutW 32, 24522
    OutW 33, 100
    OutW 34, shState
    OutW 36, shResult
    OutW 37, shEcho
    OutW 38, shTokenDone
    OutW 39, shBlockDone
    OutW 40, shError
    OutW 41, shPhysical
    OutW 42, STK_Pairs
    OutW 43, shTokenDone + shBlockDone
    OutW 44, shStage
    OutW 45, shTicks
    OutW 46, STK_RunPairs
    OutW 47, shCheck
    ' Ack is written last. Controller validation is authoritative.
    OutW 35, shAck
Fend


Function STK_RunCycle
    If MyTask <> 2 Or shPhysical <> 1 Or shPermit <> 1 Then Exit Function
    shPermit = 0
    STK_Start()

    For STK_Pair = 0 To STK_RunPairs - 1
        STK_Offset = STK_Pair * STK_Pitch

        shStage = 20
        STK_PickInfeedBlock()
        shStage = 30
        STK_PlaceBlock()
        shBlockDone = shBlockDone + 1
        STK_BlocksLeft = STK_BlocksLeft - 1

        shStage = 40
        STK_PickInfeedToken()
        shStage = 50
        STK_PlaceToken()
        shTokenDone = shTokenDone + 1
        STK_TokensLeft = STK_TokensLeft - 1
    Next STK_Pair

    shStage = 60
    STK_Return()
    STK_CycleSeconds = Tmr(0)
    Print "Direct stack complete. Placed pieces = ", 2 * STK_RunPairs
    Print "CYCLE_SECONDS = ", STK_CycleSeconds
    Print "AVG_SECONDS_PER_PIECE = ", STK_CycleSeconds /(2 * STK_RunPairs)
Fend

Function STK_Config
    ' Actual uploaded configuration: TEN tokens AND TEN blocks.
    ' Load exactly this number of EACH type. It is not total piece count.
    ' Infeed_Token/Block must represent the LOWEST piece pickup of each stack.
    STK_Pairs = 10

    ' Prior program values. Measure the real parts before commissioning.
    STK_TokenHeight = 6.0
    STK_BlockHeight = 6.0

    STK_Clearance = 1.0
    STK_Approach = 4.0
    STK_TravelSpeed = 2000.0
    STK_TravelAccel = 3000.0
    STK_PickSpeed = 2000.0
    STK_PickAccel = 2000.0
    STK_SeatSpeed = 2000.0
    STK_DepartSpeed = 1500.0
    STK_ContactAccel = 2000.0
Fend

Function STK_Prepare As Integer
    Double firstBlockZ, firstTokenZ
    Integer k
    STK_Prepare = 11
    Robot 1
    Tool 1
    If STK_Pairs < 1 Or STK_Pairs > 100 Or STK_TokenHeight <= 0 Or STK_BlockHeight <= 0 Then
        Print "Invalid loaded quantity (1..100) or piece thickness."
        Exit Function
    EndIf
    If STK_RunPairs < 1 Or STK_RunPairs > STK_Pairs Then
        Print "Requested pairs exceed the configured infeed supply."
        Exit Function
    EndIf
    If STK_Clearance <= 0 Or STK_Approach <= 0 Then
        Print "Clearance and approach must be positive."
        Exit Function
    EndIf

    shCheck = 10
    P900 = Stack_Block_1 @0
    firstBlockZ = CZ(P900)
    shCheck = 11
    P900 = Stack_Token_1 @0
    firstTokenZ = CZ(P900)
    If firstTokenZ <= firstBlockZ Then
        Print "BLOCK FIRST: teach Stack_Block_1 in the empty tray slot."
        Print "Teach Stack_Token_1 ON TOP of that first block."
        STK_Prepare = 12
        Exit Function
    EndIf

    STK_Pitch = STK_TokenHeight + STK_BlockHeight
    STK_MaxHeight = STK_TokenHeight
    If STK_BlockHeight > STK_MaxHeight Then STK_MaxHeight = STK_BlockHeight
    STK_TokensLeft = STK_Pairs
    STK_BlocksLeft = STK_Pairs
    STK_RequiredZ = -100000.0
    shCheck = 12
    P900 = Retract_Safe @0
    STK_TransferZ = CZ(P900)

    shCheck = 13
    P900 = Stack_Token_1 @0
    P900 = P900 +Z((STK_RunPairs - 1) * STK_Pitch)
    STK_CheckHeight()
    shCheck = 14
    P900 = Stack_Block_1 @0
    P900 = P900 +Z((STK_RunPairs - 1) * STK_Pitch)
    STK_CheckHeight()
    shCheck = 15
    P900 = Infeed_Token +Z((STK_TokensLeft - 1) * STK_TokenHeight) /1
    P900 = P900 @0
    STK_CheckHeight()
    shCheck = 16
    P900 = Infeed_Block +Z((STK_BlocksLeft - 1) * STK_BlockHeight)
    P900 = P900 @0
    STK_CheckHeight()
    If STK_TransferZ < STK_RequiredZ Then
        Print "Retract_Safe BASE Z = ", STK_TransferZ, "; required >= ", STK_RequiredZ
        Print "Check the loaded quantity, tray/infeed Local and transfer height."
        STK_Prepare = 13
        Exit Function
    EndIf

    ' Check every contact, approach and transfer destination before any motion.
    STK_Prepare = 10
    For k = 0 To STK_RunPairs - 1
        shCheck = 100 + k
        P900 = Infeed_Block +Z((STK_Pairs - 1 - k) * STK_BlockHeight)
        P900 = P900 @0
        If Not STK_TargetGroup() Then Exit Function
        shCheck = 200 + k
        P900 = Infeed_Token +Z((STK_Pairs - 1 - k) * STK_TokenHeight) /1
        P900 = P900 @0
        If Not STK_TargetGroup() Then Exit Function
        shCheck = 300 + k
        P900 = Stack_Block_1 @0
        P900 = P900 +Z(k * STK_Pitch)
        If Not STK_TargetGroup() Then Exit Function
        shCheck = 400 + k
        P900 = Stack_Token_1 @0
        P900 = P900 +Z(k * STK_Pitch)
        If Not STK_TargetGroup() Then Exit Function
    Next k
    shCheck = 0
    STK_Prepare = 0
Fend

Function STK_TargetGroup As Boolean
    STK_TargetGroup = False
    If Not TargetOK(P900) Then
        Print "Unreachable CONTACT, check = ", shCheck
        Exit Function
    EndIf
    If Not TargetOK(P900 +Z(STK_Approach)) Then
        Print "Unreachable APPROACH, check = ", shCheck
        Exit Function
    EndIf
    If Not TargetOK(P900 :Z(STK_TransferZ)) Then
        Print "Unreachable TRANSFER, check = ", shCheck
        Exit Function
    EndIf
    STK_TargetGroup = True
Fend

Function STK_TargetReport
    Integer result
    OnErr GoTo SHTargetError
    If MyTask <> 1 Or TaskState(2) <> 0 Then
        Print "Stop main and task 2 before running STK_TargetReport as task 1."
        Exit Function
    EndIf
    STK_Config()
    STK_RunPairs = STK_Pairs
    result = STK_Prepare()
    Print "Target report result = ", result, "; diagnostic = ", shCheck
    Print "0 = destinations/height checks passed. No motion or vacuum command."
    Exit Function
SHTargetError:
    Print "Target report conversion error = ", Err, "; diagnostic = ", shCheck
Fend

Function STK_CheckHeight
    Double neededZ
    ' Include held-part thickness below TCP as well as a free margin.
    neededZ = CZ(P900) + STK_Clearance + STK_MaxHeight
    If neededZ > STK_RequiredZ Then
        STK_RequiredZ = neededZ
    EndIf
Fend

Function STK_Start
    Robot 1
    Tool 1
    Motor On
    shStage = 10
    Power High
    Speed 100
    Accel 100, 100
    CP Off
    STK_TravelProfile()
    Print "High power requested. Transit SpeedS = ", STK_TravelSpeed

    ' Initial tool must be empty. Initial vertical path must be clear.
    Off 8
    Move Here @0 :Z(STK_TransferZ)
    Move Retract_Safe @0 :Z(STK_TransferZ)
Fend

Function STK_Return
    STK_TravelProfile()
    Move Here @0 :Z(STK_TransferZ)
    Move Retract_Safe @0 :Z(STK_TransferZ)
Fend

Function STK_PickInfeedToken
    Print "Picking infeed token; remaining = ", STK_TokensLeft
    P900 = Infeed_Token +Z((STK_TokensLeft - 1) * STK_TokenHeight) /1
    P900 = P900 @0
    STK_TravelProfile()
    Move P900 :Z(STK_TransferZ)
    Move P900 +Z(STK_Approach)
    STK_PickProfile()
    Move P900
    On 8
    ' Keep the infeed profile for the initial STK_Approach of lift.
    Move P900 +Z(STK_Approach)
    STK_TravelProfile()
    Move Here @0 :Z(STK_TransferZ)
Fend

Function STK_PickInfeedBlock
    Print "Picking infeed block; remaining = ", STK_BlocksLeft
    P900 = Infeed_Block +Z((STK_BlocksLeft - 1) * STK_BlockHeight)
    P900 = P900 @0
    STK_TravelProfile()
    Move P900 :Z(STK_TransferZ)
    Move P900 +Z(STK_Approach)
    STK_PickProfile()
    Move P900
    On 8
    ' Keep the infeed profile for the initial STK_Approach of lift.
    Move P900 +Z(STK_Approach)
    STK_TravelProfile()
    Move Here @0 :Z(STK_TransferZ)
Fend

Function STK_PlaceToken
    Print "Stack TOKEN, layer = ", 2 * STK_Pair + 2
    P900 = Stack_Token_1 @0
    P900 = P900 +Z(STK_Offset)
    STK_PlaceAtTarget()
Fend

Function STK_PlaceBlock
    Print "Stack BLOCK, layer = ", 2 * STK_Pair + 1
    P900 = Stack_Block_1 @0
    P900 = P900 +Z(STK_Offset)
    STK_PlaceAtTarget()
Fend

Function STK_PlaceAtTarget
    ' P900 is in BASE. All stack growth is vertical in BASE.
    ' Keep the orientation taught for this part; no automatic U=0 override.
    STK_TravelProfile()
    Move P900 :Z(STK_TransferZ)
    Move P900 +Z(STK_Approach)
    STK_SeatProfile()
    Move P900
    Off 8
    STK_DepartProfile()
    Move P900 +Z(STK_Approach)
    STK_TravelProfile()
    Move Here @0 :Z(STK_TransferZ)
Fend

Function STK_TravelProfile
    SpeedS STK_TravelSpeed
    AccelS STK_TravelAccel, STK_TravelAccel
Fend

Function STK_PickProfile
    SpeedS STK_PickSpeed
    AccelS STK_PickAccel, STK_PickAccel
Fend

Function STK_SeatProfile
    SpeedS STK_SeatSpeed
    AccelS STK_ContactAccel, STK_ContactAccel
Fend

Function STK_DepartProfile
    SpeedS STK_DepartSpeed
    AccelS STK_ContactAccel, STK_ContactAccel
Fend
