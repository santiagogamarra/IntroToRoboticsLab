# Epson laboratory reference sheets

[EE overview](../README.md) · [Tic-Tac-Toe functional schematic](../TicTacToe-Cell-Architecture.svg)

These three station sheets describe the general laboratory equipment. The block sheet is labeled **RC180**. The Tic-Tac-Toe Epson project identifies **RC700**. The table values here transcribe the photographed station terminal labels. The Task 3 schematic documents logical output 8 and leaves the installed connector and valve identification for an on-site check.

| Sheet | Scope | Photo |
| --- | --- | --- |
| Robot 2, 3 and 4 I/O and pneumatics | NPN terminal, power supply, actuator sensors, valves and vacuum path | [I/O and pneumatics](Station-IO-and-Pneumatics.webp) |
| Fixtures and tools | Inventory of the stations shared by Epson and ABB | [Fixtures and tools](Station-Fixtures-and-Tools.webp) |
| Station block diagram | RC180 connections, I/O panel, Ethernet hub, teach-side devices and emergency stop | [Block diagram](Station-Block-Diagram.webp) |

## Station terminal labels

| Label on the station drawing | Pin(s) printed on the station drawing |
| --- | --- |
| Input common 0–7 · Inputs 1, 2, 4, 6 | 1 · 3, 4, 6, 8 |
| Output common 0–7 · Outputs 1, 2, 3 | 17 · 11, 12, 13 |
| Input common 8–15 · Inputs 8–13 | 18 · 19, 20, 21, 22, 23, 24 |
| Input common 16–23 · Inputs 16, 17 | 34 · 35, 36 |
| Output common 8–15 · Outputs 8, 9, 10, 11 | 33 · 29, 30, 31, 43 |

The station pneumatic sheet shows four branches:

| Branch | Components shown |
| --- | --- |
| Vacuum | Air source, solenoid valve 1, vacuum generator, pressure gauge, flow control with bypass, filter and nozzle |
| Cylinder X | Solenoid valve 2, cylinder, flow control and two cylinder sensors |
| Cylinder Y | Solenoid valve 3, cylinder, flow control and two cylinder sensors |
| Pneumatic gripper | Solenoid valve 4, gripper, flow control and two gripper sensors |

## Fixtures and tools

| Station fixture or part | Qty. | Station tool | Qty. |
| --- | ---: | --- | ---: |
| End effector | 1 | Wrench | 1 |
| Tray | 2 | Screwdrivers | 2 |
| Token | 10 | Wire cutter pliers | 1 |
| Block | 10 | Long-nose pliers | 1 |
| Fixture | 1 | Cutter | 1 |
| Feeder | 1 | Scissors | 1 |
| Fixture plate | 1 | Ruler | 1 |
| Round bar | 1 | Multimeter | 1 |
| | | Spirit level | 1 |
| | | Hex key set | 1 |

The [Task 3 inventory](../../ME/README.md) lists the quantities used for Tic-Tac-Toe, including the custom board, five blocks and four tokens.
