# Task 2 · Stacking

[All tasks](../README.md) · [Robot videos](Videos/README.md) · [Simulation](Simulation/README.md) · [HMI demos](HMI-Demos/README.md)

The robot alternates a block and a round token on a single stack. It computes the pick height from the remaining stock and the placement height from the pieces already on the tower.

| Parameter | Value in the included Epson source |
| --- | --- |
| Load | 10 blocks and 10 tokens |
| Placement order | Block, token, repeated |
| Nominal piece thickness | 6 mm for each type |
| Nominal full tower height | 120 mm, from 20 pieces × 6 mm |
| Tool | Tool 1 with vacuum on digital output 8 |
| Reference points | `Infeed_Block`, `Infeed_Token`, `Stack_Block_1`, `Stack_Token_1`, `Retract_Safe` |

The height is calculated from the source parameters. The reported lab result concerns communication and operation of the HMI and Epson. Cycle time and real tower height are unrecorded for this repository snapshot.

## Epson RC+ and Weintek files

| File | Purpose |
| --- | --- |
| [2ndTask.sprj](Epson-RCplus/2ndTask.sprj) and [Main.prg](Epson-RCplus/Main.prg) | Epson RC+ project and Stacking controller source |
| [robot1.pts](Epson-RCplus/robot1.pts) · [Point list](Points.csv) | Source, tower and retract references |
| [Stacking_HMI.emtp](HMI/Stacking_HMI.emtp) | Editable EasyBuilder Pro project |
| [Stacking_HMI.exob](HMI/Stacking_HMI.exob) | Compiled Weintek panel application |
| [Register map](HMI/Mapa_Modbus.csv) · [Screen objects](HMI/Objetos_EBPro_800x480.csv) | HMI documentation for the archived implementation |
| [Init macro](HMI/STK_Init.txt) · [Cycle macro](HMI/STK_Cycle_200ms.txt) | Reference macro sources supplied with the Epson project |

## Operation and checks

| Entry or control | Function |
| --- | --- |
| `STK_HMI_Test` | Check the panel link, commands and counters with logic-only operation. |
| `STK_TargetReport` | Evaluate reachability for the configured tower and source targets. |
| `STK_InfeedPairTest` | Run the limited physical test with one block and one token. |
| `main` / `STK_Main` | Run the controller service for the full configured cycle. |
| Start / Resume | Start a prepared cycle or continue a paused cycle. |
| Pause | Pause the cycle and retain counters for resume. |
| Stop / Reset | Stop requires recovery. Reset checks the prepared state before enabling a new cycle. The physical emergency stop is independent. |

The HMI expects signature **24522** and version **100**. It displays status, counts by type, stage, error and cycle time. When changing from another exercise, confirm which application is on the physical panel and which service is active in RC+.
