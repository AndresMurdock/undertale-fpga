# Undertale on a Spartan-7 FPGA

I built a playable version of the opening Sans boss fight on an Urbana FPGA board. Use WASD to dodge bones and lasers, then time your jumps with W when the arena widens.

## FPGA gameplay

[Watch both runs on the Urbana board](media/hardware-demo.mp4)

MicroBlaze reads the USB keyboard and passes keycodes to the FPGA game logic through AXI GPIO. SystemVerilog logic updates movement and applies damage on frame boundaries and generates the HDMI image pixel by pixel.

| Wall slam | Bone wave |
| --- | --- |
| ![Warning and spikes along the floor](media/wall-slam.gif) | ![Heart dodging moving bone pairs](media/bone-wave.gif) |
| A state machine coordinates forced movement, the warning and the spikes. | Eight pairs move together using offsets from one horizontal position. Recycling stops after 300 frames. |
| **Laser volleys** | **Gravity and jumps** |
| ![Three successive beam patterns](media/lasers.gif) | ![Arena widens as the heart switches to jumping](media/gravity.gif) |
| Diagonal collisions use the sum and difference of the heart’s coordinates to check its distance from each beam. | Each side wall moves outward 40 pixels and the ceiling drops 60 pixels. The player uses W to jump through incoming gaps. |
| **Game over** | **Victory** |
| ![Heart cracking and bursting](media/game-over.gif) | ![Dialogue and exit animation](media/victory.gif) |
| A frame counter sequences the crack, moving fragments and game over text. | The renderer combines sprite ROM data with font ROM text. After 180 frames, the dialogue disappears and the sprite slides off screen. |
