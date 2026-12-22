# Undertale on a Spartan-7 FPGA

I built a playable version of the opening Sans fight from Toby Fox’s *Undertale* on an Urbana board. You control a small heart and try to survive a series of attacks. At first you can dodge in any direction. Halfway through, the arena widens, gravity kicks in, and your only way through is to time each jump.

This was my final project for ECE 385, Digital Systems Laboratory, at the University of Illinois Urbana-Champaign. I had the freedom to choose the project and decide which parts to implement in software and which to build as digital circuits. I chose this fight because the same controls and display had to support two very different kinds of movement.

The **Spartan-7 FPGA** is a chip you can configure to build digital circuits. I used a small processor on the chip called MicroBlaze to read the USB keyboard. I wrote the game logic in SystemVerilog so the hardware itself moves the heart, checks for hits, and draws each pixel on the HDMI display.

**[Download the full hardware demo (MP4, 39 seconds)](https://github.com/AndresMurdock/undertale-fpga/raw/a132d56e098909c520f8701331d3d27a2e6ae179/media/hardware-demo.mp4)** · [Open the video file on GitHub](https://github.com/AndresMurdock/undertale-fpga/blob/a132d56e098909c520f8701331d3d27a2e6ae179/media/hardware-demo.mp4)

The recording shows a winning run, a reset on the Urbana board, and a second run where the player runs out of health.

## Gameplay

**Controls** — Press any **WASD** key to start. Use **WASD** to dodge, then tap **W** for a short jump or hold it to jump higher.

| Wall slam | Bone wave |
| --- | --- |
| ![The heart hits the floor before spikes appear](media/wall-slam.gif) | ![The heart follows gaps in a moving wave of bones](media/bone-wave.gif) |
| A state machine takes over movement for the slam, then gives you 40 frames to dodge the spikes. | One moving X coordinate drives eight pairs of bones, spaced 24 pixels apart. |
| **Lasers** | **Gravity** |
| ![Straight, diagonal and low laser beams](media/lasers.gif) | ![The arena widens and bones approach from both sides](media/gravity.gif) |
| Each volley lasts half a second. The diagonal beams use the sum and difference of X and Y to detect hits. | The arena widens by 80 pixels. Tracking jumps in quarter-pixel steps gives finer control over jump height. |
| **Game over** | **Victory** |
| ![The heart breaks apart at zero health](media/game-over.gif) | ![Sans speaks and slides off screen](media/victory.gif) |
| At zero health, a frame counter times when the heart splits, the pieces scatter, and the text appears. | After eight pairs of obstacles, the game switches sprites, displays the dialogue for three seconds, then slides the boss off screen. |

## How it works

### From the keyboard to the screen

I reused three components from earlier coursework. The USB interface reads key presses, the HDMI output sends pixels to the monitor, and a small read-only memory (ROM) stores the shapes of letters and symbols. I built the movement, attacks, collision checks, and animations around those components.

For example, holding **W** and **D** moves the heart diagonally. Here’s how those two key presses reach the game.

1. A C program running on MicroBlaze reads the keyboard through a MAX3421E USB controller. The processor communicates with that controller over a serial connection called SPI.
2. The program packs up to four key codes into one 32-bit value. It writes that value to AXI GPIO, a set of registers that lets the processor pass data to the game circuits.
3. The movement logic checks all four key codes. When it finds both **W** and **D**, it moves the heart up and to the right on the next frame.

The game updates positions and health once per frame, about 60 times per second. The display needs a color for every pixel within that same frame. As the display scans across the 640 × 480 image, the color mapper checks which objects cover the current pixel and chooses how much red, green, and blue to send to the monitor. This lets the FPGA draw the game without storing a full frame in memory.

### Timing the attacks

The opening slam temporarily takes control away from the player. Once the heart reaches the wall, a state machine shows a warning for 40 frames and raises the spikes for 24.

For the bone wave, I only needed to track one horizontal position. The other seven pairs follow at 24-pixel intervals, with the gaps set at varying heights. After 300 frames the pairs stop wrapping around and move off screen. The laser heads can start flying in while the last bones are leaving, but they wait until the wave clears to fire.

Each volley fires for 30 frames. The straight beams use horizontal and vertical bounds. For the diagonal beams, the logic checks the sum or difference of the heart’s X and Y coordinates. Those values stay constant along a 45-degree line, so a range around each value gives the beam its width.

### Movement and damage

The heart starts with 92 health points (HP). For the bone wave, the collision logic finds the closest point on each bone to the center of the heart and checks whether it falls within the six-pixel hit radius. Continuous contact costs one HP every other frame. Each point lost turns one column of the yellow health bar red.

After the lasers, each side of the arena moves out 40 pixels and the ceiling drops 60 pixels. The heart stays centered horizontally. Whole-pixel steps made the jump feel too coarse, so I tracked height and speed in quarter-pixel units and converted the height to screen pixels for drawing.

### Sprites and text

A sprite is a small image, like the boss or one of the laser heads. Each sprite takes up 64 rows of ROM. A row holds 128 bits, with two bits selecting the color of each of its 64 positions. To draw the boss at twice the size, the renderer uses the same color for a 2 × 2 block of screen pixels.

The dialogue, HP label, and game over text use the font ROM. The heart is also a character in that ROM. I reused it at two sizes, one for gameplay and a larger one for the game over animation.

## Hardware results

I tested both endings on the board. I also used Vivado to check whether signals reached their destinations in time and stayed stable long enough to be captured. The design passed both checks, with **1.858 ns of setup slack** and **0.015 ns of hold slack**. These numbers are the smallest timing margins Vivado reported for each check.

| Resource | Used | Available |
| --- | ---: | ---: |
| Logic lookup tables (LUTs) | 17,473 | 32,600 |
| Single-bit storage elements (flip-flops) | 2,854 | 65,200 |
| On-chip memory blocks (BRAM) | 8 | 75 |
| Arithmetic units (DSP slices) | 58 | 120 |

## Where to find the code

| File | What it does |
| --- | --- |
| [mb_usb_hdmi_top.sv](undertale/undertale.srcs/sources_1/imports/design_source/mb_usb_hdmi_top.sv) | Connects MicroBlaze, the game modules, and the HDMI output. |
| [lw_usb_main.c](vitis_workspace/undertale_game/src/lw_usb_main.c) | Reads keyboard reports and sends keycodes to the hardware. |
| [ball.sv](undertale/undertale.srcs/sources_1/imports/design_source/ball.sv) | Moves the heart, enforces arena boundaries, and handles jumping. |
| [wall_slam.sv](undertale/undertale.srcs/sources_1/new/wall_slam.sv) | Controls the forced movement, warning, and spikes. |
| [bone.sv](undertale/undertale.srcs/sources_1/new/bone.sv) | Tracks the moving bone wave and when it wraps around. |
| [Bone_Cross_Jump.sv](undertale/undertale.srcs/sources_1/new/Bone_Cross_Jump.sv) | Moves one configurable obstacle column. Four instances alternate between incoming pairs. |
| [Color_Mapper.sv](undertale/undertale.srcs/sources_1/imports/design_source/Color_Mapper.sv) | Coordinates the fight, checks collisions, tracks HP, and draws the scene. |

## Running it on the board

I used an Urbana board with a Xilinx Spartan-7 XC7S50, a USB keyboard, an HDMI monitor, and Vivado and Vitis 2022.2. The repository contains the project sources. The bitstream, exported hardware platform, and executable need to be built locally.

1. Clone the repository and open [undertale.xpr](undertale/undertale.xpr) in Vivado. Keep the [HDMI IP folder](RD_hdmi_ip2020/) alongside the undertale folder so Vivado can find it.
2. Check that **mb_usb_hdmi_top** is the synthesis top. Generate the bitstream, then export the hardware as an XSA with the bitstream included.
3. In Vitis, create a MicroBlaze standalone platform from the XSA. Create an empty C application for that platform and import the contents of [undertale_game/src](vitis_workspace/undertale_game/src/), including the USB driver subfolder. Build the application.
4. Connect the board to the computer with the programming cable. Plug the keyboard into the board’s USB host port and connect the monitor over HDMI. Program the FPGA and run the application on MicroBlaze.
5. Press any **WASD** key to start. Use **WASD** to dodge, then **W** to jump once the arena widens. Reset the board to play again.
