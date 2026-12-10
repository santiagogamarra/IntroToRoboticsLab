# ME · Mechanical design

[Task 3 overview](../README.md)

The board has nine cells. Each has a seat for a round token and a surrounding profile for a block. Two source trays hold the pieces available at the start of the game. A vacuum tool transfers the pieces without changing the board or tray geometry.

![Mechanical drawing of the Tic-Tac-Toe board](Tools%20and%20Parts/TABLERO%20TATETI.PNG)

| Component | Qty. used in this task | Purpose | Models |
| --- | ---: | --- | --- |
| Board | 1 | 3D-printed placement area for X and O | [SolidWorks part](Tools%20and%20Parts/TABLERO%20TATETI.SLDPRT) · [STEP](Tools%20and%20Parts/TABLERO%20TATETI.STEP) · [SolidWorks drawing](Tools%20and%20Parts/TABLERO%20TATETI.SLDDRW) |
| Block | 5 | X pieces | [STEP](Tools%20and%20Parts/Block.step) |
| Token | 4 | O pieces | [STEP](Tools%20and%20Parts/Token.step) |
| Part tray | 2 | Piece sources and collection destinations | [STEP](Tools%20and%20Parts/Part%20Tray.step) |
| Vacuum end effector | 1 | Grips and releases both piece types | [STEP assembly](Tools%20and%20Parts/EOAT_Assembly_Suction.step) |
| Workcell | 1 | Robot and fixture workspace | [STEP](Tools%20and%20Parts/Work%20Cell.step) |

The [model files](Tools%20and%20Parts/) also include Epson simulation geometry. Refer to the [point and Local map](../README.md#taught-points-and-coordinate-frames) when identifying the physical board and tray positions.
