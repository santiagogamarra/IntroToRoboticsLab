# EE · Wiring, HMI and GUI

[Task 3 overview](../README.md) · [Lab reference sheets](Lab-Reference/README.md) · [Validation and recovery](../Results/README.md)

![Functional schematic of the Epson RC700 cell](TicTacToe-Cell-Architecture.svg)

## Wiring and pneumatics

| Connection | Function | Documentation |
| --- | --- | --- |
| RC+ PC ↔ controller | Programs the robot and opens the desktop GUI. | USB is selected in the saved RC+ project. |
| Weintek HMI ↔ controller | Exchanges game commands and status over Ethernet. The panel is the Modbus TCP client. | The commissioning record lists TCP port **1502** and station **1**. The team confirmed physical panel operation. |
| 24 V DC supply → HMI | Panel power. | Nominal voltage from the [Weintek MT8072iP specification](https://www.weintek.com/Product/Model/MT8072iP). |
| Controller → manipulator | Commands the arm through the Epson robot connection. | The saved configuration identifies the RC700 and six-joint robot. The exact manipulator model still needs its nameplate recorded. |
| Digital output 8 → vacuum actuation | `On 8` enables suction, and `Off 8` releases the piece. The code waits 0.5 s after each transition. | Logical output verified in SPEL+. The installed terminal, common and valve path still need physical traceability. |
| Air source → vacuum assembly | The station reference shows the air supply, solenoid, vacuum generator, gauge, filter and nozzle. | [Station sheets](Lab-Reference/README.md) explain the reference circuit. |
| Physical emergency stop | Independent controller safety hardware. | See [Epson RC700 documentation](https://download.epson.biz/robots/data/us/English/RC700_Controller.pdf) and the laboratory procedure. |

The source uses timed suction and release. The operator verifies the piece with the physical setup. Record the connector and valve markings from the task's actual panel before producing a terminal-level drawing.

## Weintek HMI

The **MT8072iP** touchscreen shows the selected row and column, board state, active player, result, remaining pieces, and communication status. The operator has Start Logic, Start Robot, Confirm Move, Collect Pieces and End Session.

| File | Use |
| --- | --- |
| [TicTacToe_HMI.emtp](Weintek%20HMI%20Project/TicTacToe_HMI.emtp) | Editable EasyBuilder Pro application |
| [TicTacToe_HMI.exob](Weintek%20HMI%20Project/TicTacToe_HMI.exob) | Compiled application for the physical panel |

![Early offline EasyBuilder Pro HMI preview](Weintek_HMI_Offline_Preview.webp)

The screenshot records the offline screen layout. Later commissioning verified operation on the physical panel.

### Modbus TCP data exchange

The commissioning setup used the standard EasyBuilder Pro Modbus TCP driver with **one-based register numbers** and 16-bit words. The HMI writes a packed command and changes its heartbeat. The controller publishes command receipt, completion, and the latest board snapshot.

| Direction | EasyBuilder Pro address | Purpose |
| --- | --- | --- |
| HMI → RC700 | `4x32` | Request word, sequence × 256 + command |
| HMI → RC700 | `4x33` | Heartbeat |
| HMI → RC700 | `4x34` | Diagnostic echo input |
| RC700 → HMI | `3x32`, `3x33` | Signature **12345**, protocol version **100** |
| RC700 → HMI | `3x34`, `3x35` | Snapshot revision and status flags |
| RC700 → HMI | `3x36`–`3x39` | Acknowledgement and completion frames and codes |
| RC700 → HMI | `3x40`–`3x44` | Player, result, move count and stock |
| RC700 → HMI | `3x49`–`3x57` | Board cells, mirrored to `LW127`–`LW135`. Values 0, 1 and 2 mean empty, X and O. |
| RC700 → HMI | `3x58`–`3x60` | Session mode, error and diagnostic echo |

The board uses visual row order. Display commands 1–9 select cells, 10 starts a logic session, 11 starts a physical session, 20 collects the pieces, and 90 ends an empty session. The baseline keeps a sequence number so a request held in the register is processed once during normal service. The HMI tracks acknowledgement and completion separately.

[Complete register map](Protocol/MODBUS_MAP.csv) · [Commands](Protocol/COMMANDS.csv) · [Responses](Protocol/RESPONSES.csv) · [Status flags](Protocol/FLAGS.csv) · [Board mapping](Protocol/BOARD_MAPPING.csv)

## Epson RC+ desktop GUI

`frmTTT` has the same game flow and displays the current selection and stock. The form posts its requests to the game program while a timer refreshes the display. Logic mode exercises the game state without commanding motion. Robot mode uses the taught contacts. Operate the game through one interface at a time.

![Desktop GUI showing an X in the centre and rejecting a repeat move](Epson_GUI_Logic_Test.webp)

| Epson source | Function |
| --- | --- |
| [Main.prg](Epson-RCplus-Baseline/Main.prg) | Modbus service, command validation, heartbeat and publishing |
| [Main_TicTacToe_v1.prg](Epson-RCplus-Baseline/Main_TicTacToe_v1.prg) | Rules, point checks, movement and collection |
| [frmTTT.prg](Epson-RCplus-Baseline/frmTTT.prg) · [TicTacToeIRL.gui](Epson-RCplus-Baseline/TicTacToeIRL.gui) | Desktop event handlers and form layout |
| [Source version notes](Epson-RCplus-Baseline/README.md) | Differences between the archived files and the commissioned setup |
