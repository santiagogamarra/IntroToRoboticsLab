# Robotic Tic-Tac-Toe

Introduction to Robotics Lab · Final Project · UPTP 1151 · Group B2 (Tuesday)

## Project Introduction

Two players take turns choosing squares on a 3 × 3 board. An Epson robot uses a vacuum gripper to pick one of five blocks for X or one of four round tokens for O and place it in the selected square. The board is 3D-printed, with each square shaped to accept either piece.

The Epson RC+ program tracks the active player and the board state, rejects occupied squares, and detects a win or a draw. When a game ends, **Collect** returns the pieces to their original tray positions so the board is ready for another game.

## Simulation

[Watch the Epson RC+ simulation](Simulation/Epson_RC_Pick_and_Place.mp4). The recording shows the virtual workcell and the robot moving from the trays to the board during a pick-and-place test.

## EE (Electrical Engineering)

The Epson RC700 runs the game and robot motion and switches the vacuum gripper through a digital output. The PC operator interface uses Epson RC+ GUI Builder. The Weintek touchscreen has a separate EasyBuilder Pro project, with Modbus TCP over Ethernet specified for the controller link.

[Wiring, HMI, and GUI documentation](EE/README.md)

## ME (Mechanical Engineering)

The mechanical files cover the board, block, token, part tray, vacuum end effector, and workcell. They include SolidWorks, STEP, and Epson simulation formats.

[Part models](ME%20%28Part%27s%20Model%29/Tools%20and%20Parts/) · [Board drawing](ME%20%28Part%27s%20Model%29/Tools%20and%20Parts/TABLERO%20TATETI.PNG)

