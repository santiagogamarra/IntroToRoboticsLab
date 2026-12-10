# Epson RC+ source baseline

[EE overview](../README.md) · [Commissioning record](../../Results/README.md)

This directory contains the team's archived Epson project used as a starting point for HMI integration. It includes [TicTacToeIRL.sprj](TicTacToeIRL.sprj), the SPEL+ and GUI files, and [robot1.pts](robot1.pts). The [point list](Points.csv) exports the taught contact positions, orientation fields, and Local numbers from that file.

| Item | Archived source | Documented working setup |
| --- | --- | --- |
| Modbus service wait | `Main.prg` contains `Wait .02`. | During commissioning it was changed to `Wait .2`. |
| HMI cyclic update | The project and its Modbus map define the shared interface. | The HMI's `TTT_Cycle` was enabled with a 200 ms period. The native HMI files are in [Weintek HMI Project](../Weintek%20HMI%20Project/). |
| Coordinates | `robot1.pts` records point coordinates and their Local references. | The relevant Local definitions and calibrated Tool 1 were available on the controller. |
| Physical start | `TTT_MB_Test` supports logic testing. `main` or `TTT_MB_Run` starts the physical-capable service. | The empty tool was positioned at the taught P100 standby using the lab procedure. |

The final controller backup and exact final Epson RC+ export are pending. The archived sources support code review and point inspection. Use the validated settings from the live controller when restoring the physical cell.
