# EE — Wiring, HMI, and GUI

[Back to project overview](../README.md)

## Wiring

The Epson RC700 executes the SPEL+ program. The PC project is configured to connect to the controller over USB. The physical Weintek panel was tested with the controller over Modbus TCP on Ethernet. The team confirmed piece placement, Collect Pieces, and End Session.

```mermaid
flowchart TD
    PC["PC · Epson RC+ GUI"] <-->|"USB"| RC["Epson RC700"]
    HMI["Weintek MT8072iP"] <-->|"Modbus TCP over Ethernet"| RC
    PSU["24 V DC supply"] --> HMI
    RC -->|"Robot connection"| ARM["Epson robot"]
    RC -->|"Digital output 8"| VAC["Vacuum actuation"]
```

| Connection | Function | Evidence or verification |
| --- | --- | --- |
| PC ↔ RC700 | Epson RC+ programming and desktop GUI | USB selected in the saved Epson project |
| RC700 ↔ robot | Motion control through the robot connection | Record the arm model from its nameplate |
| HMI ↔ RC700 | Game commands and status over Ethernet. HMI is the Modbus TCP client and the RC700 is the server, using port 1502 and station 1 in the documented lab configuration. | Tested with the physical HMI and RC700 |
| DC supply → HMI | Nominal 24 V DC panel power | Manufacturer specification. Record the terminals used in the lab. [Weintek specifications](https://www.weintek.com/Product/Model/MT8072iP) |
| RC700 digital output 8 → vacuum actuation | `On 8` commands suction and `Off 8` commands release | Confirm the physical connector and pin, output common, actuator model and any interface used |

The game program waits 0.5 s after commanding suction or release. It uses timing for the transfer sequence. Pickup verification at the cell is visual because the program has no grip-confirmation input.

The diagram shows functional connections. For the as-built wiring, add a labeled photo or connector drawing showing the HMI supply terminals, Ethernet connection, and the path from RC700 output 8 to the vacuum actuator.

## HMI — Weintek MT8072iP

The EasyBuilder Pro project defines the touchscreen layout. It provides row and column selection, move confirmation, game mode selection, Collect and End. The display shows the 3 × 3 board, active player, result, and remaining pieces.

- [Editable EasyBuilder Pro project (.emtp)](Weintek%20HMI%20Project/TicTacToe_HMI.emtp)
- [Compiled Weintek HMI application (.exob)](Weintek%20HMI%20Project/TicTacToe_HMI.exob)

The HMI sends commands and a heartbeat over Modbus TCP. The RC700 returns the board state, game status, and a response indicating whether each request was accepted and completed.

| Data | EasyBuilder Pro addresses |
| --- | --- |
| HMI requests and heartbeat | Remote `4x32` and `4x33` |
| RC700 acknowledgement and completion | Remote `3x36`–`3x39` |
| Board state from the RC700 | Remote `3x49`–`3x57`, displayed locally in `LW127`–`LW135` |

![Weintek touchscreen layout running in EasyBuilder Pro offline simulation with a No Communication status](Weintek_HMI_Offline_Preview.webp)

*Early offline preview of the screen layout in EasyBuilder Pro. The physical panel and RC700 were subsequently tested together in the lab.*

## GUI — Epson RC+ GUI Builder

The desktop form `frmTTT` sends player requests to the SPEL+ game program. Players select the column and row, then press **Confirm**. The form displays the board, the active player, and the current status. **Start Logic** runs the game logic without motion, while **Start Robot** uses the physical pick-and-place program. **Collect** clears the board by returning pieces to their trays, and **End** closes the game session after collection.

| Epson project file | Role |
| --- | --- |
| `TicTacToeIRL.gui` and `frmTTT.prg` | GUI layout, button handlers, and board refresh |
| `Main_TicTacToe_v1.prg` | Move validation, turn and result tracking, robot transfers, collection, and output 8 |

![Epson RC+ desktop GUI in logic-test mode showing an X in the center square and an occupied-square message](Epson_GUI_Logic_Test.webp)

*Desktop GUI in logic-test mode after X took the center square. The form shows O's turn and rejects a second move to the same square.*
