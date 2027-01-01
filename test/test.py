# SPDX-FileCopyrightText: © 2027 Chimera SoC
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles


async def load_reg(dut, sel, val):
    dut.ui_in.value = val & 0xFF
    dut.uio_in.value = ((sel & 0x7) << 1) | 0x01  # load_en = 1
    await ClockCycles(dut.clk, 1)


@cocotb.test()
async def test_chimera_gpu(dut):
    dut._log.info("Starting Chimera Mini GPU test (sky130)")
    clock = Clock(dut.clk, 100, unit="ns")  # 10 MHz
    cocotb.start_soon(clock.start())

    # Reset
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 5)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 2)

    # Check bidirectional enable mask: uio[7:5] outputs, uio[4:0] inputs
    assert int(dut.uio_oe.value) == 0b1110_0000

    # Load triangle (7,1), (1,13), (13,11)
    await load_reg(dut, 0, 7)
    await load_reg(dut, 1, 1)
    await load_reg(dut, 2, 1)
    await load_reg(dut, 3, 13)
    await load_reg(dut, 4, 13)
    await load_reg(dut, 5, 11)

    # Pulse start (uio_in[4] = 1)
    dut.uio_in.value = 0x10
    await ClockCycles(dut.clk, 1)
    dut.uio_in.value = 0x00

    # Count covered pixels until done (uio_out[7] == 1)
    inside_hits = 0
    done = False
    for _ in range(300):
        await ClockCycles(dut.clk, 1)
        uo = int(dut.uio_out.value)
        if (uo & 0x40) and (uo & 0x20):  # px_valid & px_inside
            inside_hits += 1
        if uo & 0x80:  # done
            done = True
            break

    dut._log.info(f"Triangle rasterized: {inside_hits} pixels inside, done={done}")
    assert done, "Rasterizer did not assert done"
    assert 50 < inside_hits < 120, f"Unexpected pixel count: {inside_hits}"
