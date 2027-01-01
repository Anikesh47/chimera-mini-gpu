<!---
This file is used to generate your project datasheet. Please fill in the information below and delete any unused sections.
--->

## How it works

**Chimera Mini GPU Rasterizer** (`tt_um_chimera_gpu`) is a compact hardware **signed half-space edge-function triangle rasterizer** extracted from the Monolithic Chimera SoC project.

On every clock cycle after receiving a `start` pulse, the rasterizer sweeps a `16 × 16` screen-space grid `(cur_x, cur_y)` and evaluates three signed edge functions against the three triangle vertices `(v0_x, v0_y)`, `(v1_x, v1_y)`, and `(v2_x, v2_y)`. Both clockwise (CW) and counter-clockwise (CCW) winding orders are accepted.

- **Vertex loading:** Assert `uio_in[0]` (`load_en = 1`), select register `0..5` with `uio_in[3:1]` (`v0_x, v0_y, v1_x, v1_y, v2_x, v2_y`), and place the 8-bit signed coordinate on `ui_in[7:0]`.
- **Raster execution:** Pulse `uio_in[4]` (`start = 1`) for one clock cycle.
- **Pixel stream output:** `uo_out[7:4]` emits `px_x[3:0]`, `uo_out[3:0]` emits `px_y[3:0]`, `uio_out[5]` outputs `px_inside` (`1` when inside the triangle), `uio_out[6]` outputs `px_valid`, and `uio_out[7]` pulses `done` at the end of the frame.

## How to test

1. Pull `rst_n` low for at least 3 clock cycles (with `ena = 1`) to reset the rasterizer and load the default triangle `(8,1), (2,14), (14,12)`.
2. Optionally load custom vertex coordinates via `ui_in[7:0]` with `uio_in[0] = 1` and `uio_in[3:1]` selecting `0..5`.
3. Pulse `uio_in[4] = 1` for 1 clock cycle to start the `16 × 16` scan.
4. Capture `(px_x, px_y, px_inside)` on every cycle where `uio_out[6]` (`px_valid`) is high until `uio_out[7]` (`done`) asserts.

Verified in **Verilator 5.054** (`tb_tt_um_chimera_gpu`) at 25 MHz with triangle `(7,1), (1,13), (13,11)` returning `72` covered pixels.

## External hardware

No external hardware required. Optional logic analyzer or microcontroller host can drive `ui_in`/`uio_in` and sample `uo_out`/`uio_out` to display the `16 × 16` rasterized triangle.
