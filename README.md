# Introduction to Robotics Lab

NTUST · UPTP 1151 · Group B2 (Tuesday)

Three Epson robot exercises use a vacuum end effector and taught positions to handle tokens and blocks. Pick and Place fills a tray, Stacking builds an alternating tower, and Tic-Tac-Toe turns the workcell into a two-player game operated from a touchscreen or a PC.

| Task | Operation | Deliverables | Videos |
| --- | --- | --- | --- |
| [Task 1 · Pick and Place](Task-1-Pick-and-Place/README.md) | Move three tokens and three blocks from the infeed through alignment to the destination tray. | Epson RC+ project, points, HMI macros and register map | [Pick and Place](Task-1-Pick-and-Place/Videos/README.md) |
| [Task 2 · Stacking](Task-2-Stacking/README.md) | Pick blocks and tokens from separate stacks and alternate them in one tower. | Epson RC+ project, points, editable and compiled Weintek projects | [Stacking](Task-2-Stacking/Videos/README.md) |
| [Task 3 · Tic-Tac-Toe](Task-3-TicTacToe/README.md) | Place X and O pieces on a 3 × 3 board, detect the result and return the pieces to their source slots. | Simulation video, EE and ME documentation, CAD, HMI, GUI, and integration results | [Tic-Tac-Toe](Task-3-TicTacToe/Videos/README.md) |

## Shared workcell

| Item | Use |
| --- | --- |
| Epson robot and RC700 configuration | The saved projects identify the controller as RC700. Epson RC+ and SPEL+ are used for programming. |
| Vacuum tool | The task sources use Tool 1 and digital output 8 for suction and release. |
| Fixtures | Trays, source positions and alignment or placement fixtures vary with the exercise. Each task documents its own point labels and Locals. |
| Operator interfaces | Weintek EasyBuilder Pro projects communicate by Modbus TCP. Tic-Tac-Toe also has an Epson RC+ GUI. |

See the [Tic-Tac-Toe cell schematic](Task-3-TicTacToe/EE/TicTacToe-Cell-Architecture.svg), [lab reference sheets](Task-3-TicTacToe/EE/Lab-Reference/README.md) and [simulation video](Task-3-TicTacToe/Videos/Epson_RC_Pick_and_Place.mp4).

The [Group B1 repository](https://github.com/mathinvernizzi/Intro-to-Robotics-Tutorial-B1) served as a reference for the documentation structure.
