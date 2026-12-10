# Tic-Tac-Toe validation and recovery

[Task 3 overview](../README.md) · [Integration report in Spanish](Resumen_Integracion_HMI_Epson_TicTacToe.pdf)

## What was checked

| Check | Evidence and outcome |
| --- | --- |
| Virtual pick-and-place | The [RC+ recording](../Simulation/Epson_RC_Pick_and_Place.mp4) shows the arm operating between the trays and board in the virtual cell. |
| Desktop GUI logic | An X appears in the centre after a move. A repeat request for that square is rejected. [GUI screenshot](../EE/Epson_GUI_Logic_Test.webp) |
| Modbus link with the controller | During commissioning the controller returned the expected signature **12345** and protocol version **100**. A changing heartbeat confirmed incoming HMI communication. |
| Physical setup check | After updating the Local definitions, the target check passed for the board and source points, including P103. |
| Physical Weintek operation | The team confirmed that the panel and Epson operated together, including placement, collection and session end. |

## Problems resolved

| Symptom | Finding and correction |
| --- | --- |
| `No Communication` despite successful Modbus reads | `TTT_Cycle` needed periodic operation to send the heartbeat. The HMI cycle was set to 200 ms. Changing the Epson service wait from `Wait .02` to `Wait .2` resolved the observed HMI status rejection. |
| Coordinate conversion error 4007 during the setup check | Stage messages identified P103. Updating the required Local definitions made it reachable and let the setup check pass. |
| `Start Robot` did not initiate motion | The request reached the Epson, and its standby check stopped the start because the first joint differed from taught P100. The team positioned the empty tool at P100 and retried. |
| The HMI and backend displayed different columns | The view intentionally reverses the columns in both the command and display mapping. Row is unchanged. |
| Physical panel initially showed `Device No Response` | The team checked panel networking, the downloaded project and the active controller service. The physical panel later worked. The final panel IP/mask and the exact last change were unrecorded. |

## Recovery after another task uses the cell

1. Restore the saved Epson RC+ project and review the controller backup for the working Tool/TCP, Locals, I/O and Modbus settings.
2. Load the corresponding `.exob` onto the Weintek panel if another application was used. Confirm the panel and controller network settings for the current lab.
3. Use `TTT_MB_Test` to check game logic and the link. Then repeat `TTT_CheckPhysicalSetup` and the laboratory's reduced-speed commissioning procedure before physical operation.
4. Confirm the board is empty, the pieces are in their taught source slots and the empty tool is at P100 before enabling a physical session.

Endpoint checks confirm reachability. Physical route clearance is checked in the lab. The installed terminal-level wiring and the final controller backup are the remaining records to collect.
