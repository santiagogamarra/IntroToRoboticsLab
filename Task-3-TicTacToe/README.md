# Task 3 · Robotic Tic-Tac-Toe

[All tasks](../README.md) · [Robot videos](Videos/README.md) · [Simulation](Simulation/README.md) · [HMI demos](HMI-Demos/README.md) · [EE](EE/README.md) · [ME](ME/README.md) · [Validation](Results/README.md)

Two players select squares on a **3 × 3 board**. The Epson robot places a block for X or a round token for O. The controller validates the move, executes one pick-and-place cycle, updates the board and checks for a win or draw. **Collect Pieces** returns all played pieces to their original positions. **End Session** closes an empty session.

![Tic-Tac-Toe cell architecture showing the RC700, HMI, GUI, vacuum branch and inventory](EE/TicTacToe-Cell-Architecture.svg)

## Deliverables

| Area | Contents |
| --- | --- |
| [Simulation](Simulation/README.md) | Epson RC+ video of the virtual workcell and the pick-and-place sequence, plus the archived simulation project |
| [EE · Wiring, HMI and GUI](EE/README.md) | Project schematic, station sheets, EasyBuilder projects, GUI, register map and Epson source snapshot |
| [ME · Mechanical design](ME/README.md) | 3D-printed board, fixtures, suction tool, pieces, workcell models and drawing |
| [Results and recovery](Results/README.md) | Confirmed hardware checks, errors resolved and controller data needed to restore the setup |

## Game and robot sequence

1. In the HMI or PC GUI, select a row and column and confirm the move. The program rejects an occupied square.
2. The controller selects the next available piece from the active player's stock. X uses up to five blocks and O uses up to four tokens.
3. With Tool 1, the robot approaches the source contact, applies suction, retracts, crosses at the BASE transfer height, releases the piece at its board contact and retracts again.
4. The program records the square and the piece's source after the transfer. It checks the three rows, three columns and two diagonals, then changes turns or reports the result.
5. Collect returns pieces to the saved source contacts in reverse board-cell order. The empty board is ready for the next session.

## Taught points and coordinate frames

| Points | Count | Role | Locals in the included point snapshot |
| --- | ---: | --- | --- |
| P100 | 1 | Standby with an empty tool and reference for the common BASE transfer height | 0 |
| P101–P109 | 9 | Board contacts for X blocks | 1 |
| P111–P119 | 9 | Board contacts for O tokens | 1 |
| P201–P205 | 5 | Individual block sources | 2 or 3 |
| P211–P214 | 4 | Individual token sources | 2 or 3 |

These **28 required points** serve the physical sequence. The saved project also contains an unused P0. [Point list exported from the baseline](EE/Epson-RCplus-Baseline/Points.csv) · [Board-to-point mapping](EE/Protocol/BOARD_MAPPING.csv)

The two contact sets let the same square accept types with different contact geometry. In the saved board points, adjacent columns are 51 mm apart along X. Adjacent rows are 51.0 and 51.3 mm apart along Y. The block contact is at local Z = 3.5 mm and the token contact at local Z = 2.0 mm. Conversion to BASE precedes setting the transfer Z, which comes from P100. In the documented setup it was 60 mm. These values describe the saved setup.

Columns are mirrored between display and backend: **internal column = 4 − display column**, with the row unchanged. The display top-left square therefore uses **P103 for a block** and **P113 for a token**.

## HMI and desktop GUI

Both interfaces call the same SPEL+ game logic. The Weintek panel communicates over Ethernet using Modbus TCP. The desktop form `frmTTT` can test the game logic and operate the robot from Epson RC+.

- [Editable HMI project](EE/Weintek%20HMI%20Project/TicTacToe_HMI.emtp) · [Compiled panel application](EE/Weintek%20HMI%20Project/TicTacToe_HMI.exob)
- [Wiring and protocol](EE/README.md) · [Epson source and version notes](EE/Epson-RCplus-Baseline/README.md)

## Results

The team confirmed physical operation of the Weintek panel with the Epson, including **piece placement, Collect Pieces, and End Session**. The simulator video documents the virtual pick-and-place sequence. The [validation notes](Results/README.md) record the communication, coordinates and standby issues resolved in the lab.
