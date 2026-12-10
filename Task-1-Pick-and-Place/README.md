# Task 1 · Pick and Place

[All tasks](../README.md) · [Videos](Videos/README.md) · [HMI](HMI/)

The Epson robot transfers **three tokens followed by three blocks**. Each piece goes from the infeed to the alignment fixture, where it is released and picked again, then to its assigned tray slot. The controller counts a piece after the transfer to the tray.

## Cycle

1. Approach the current piece at the infeed. The source height is adjusted by the piece index and the configured 6 mm thickness.
2. Use vacuum to transfer the piece to the alignment fixture. Release, align and pick up the piece again.
3. Place the piece at the corresponding slot in the tray. Retraction and stock update prepare for the next transfer.
4. Repeat for all tokens, then for all blocks. Return to the taught retract point at the end of the cycle.

## Epson RC+ project

| File or entry | Purpose |
| --- | --- |
| [LocalAndToolsll.sprj](Epson-RCplus/LocalAndToolsll.sprj) | RC+ project descriptor |
| [Main.prg](Epson-RCplus/Main.prg) | Pick and Place HMI source, revision 3, with the task-specific physical sequence |
| [robot1.pts](Epson-RCplus/robot1.pts) · [Point list](Points.csv) | Labels and local-frame assignments from the archived points |
| `main` | Logic and HMI communication mode |
| `PP_HMI_Check` | One token and one block using the reduced-speed profile |
| `PP_HMI_Run` | Full configured physical cycle |

| Taught points | Local in the saved project | Use |
| --- | ---: | --- |
| `Infeed_Token`, `Infeed_Block` | 1 | Pick reference for each source stack |
| `Align_Token`, `Align_Block` | 2 | Token and block alignment contacts |
| `Tray_Token`, `Tray_Block` | 3 | Tray reference for each piece type |
| `Retract_Safe` | 0 | Taught clearance and recovery position |

In revision 3, an ordinary start checks the taught retract target and the current BASE Z against the retract height. After an interrupted physical cycle, recovery checks the six joint angles against the taught retract posture. Verify the fixtures and transfer clearance in the actual cell before operating the physical task.

## HMI

The Pick and Place screen was adapted from the team's Stacking layout. Its controller service uses signature **16421**, version **210**, and a separate range of commands and heartbeat values. The screen provides Start/Resume, Pause, Stop and Reset, with independent token and block counts.

- [Editable EasyBuilder Pro project](HMI/PickAndPlace_HMI.emtp) and [compiled Weintek application](HMI/PickAndPlace_HMI.exob)
- [Modbus register map](HMI/Mapa_Modbus.csv)
- [HMI initialization macro](HMI/PP_Init.txt) and [200 ms communication macro](HMI/PP_Cycle_200ms.txt)
- [Controller target diagnostics](HMI/Diagnosticos_Destino.csv)

The HMI folder includes the revision 2 adaptation source and the saved panel files. A recording of the exact revision 3 pairing is pending. After switching tasks, load the matching compiled panel application and use the logic mode to verify the project signature and HMI commands before a physical run.
