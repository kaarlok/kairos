# SPDX-FileCopyrightText: © 2024 Tiny Tapeout
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

CLKS_PER_BIT = 521  # must match uart_tx in src/project.v


def tx(dut):
    return (int(dut.uo_out.value) >> 4) & 1


@cocotb.test()
async def test_project(dut):
    dut._log.info("Start")

    # Set the clock period to 10 us (100 KHz)
    clock = Clock(dut.clk, 10, unit="us")
    cocotb.start_soon(clock.start())

    # Reset; set the byte early so it is through the input synchronizer by release
    dut._log.info("Reset")
    dut.ena.value = 1
    dut.ui_in.value = 0xA5
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    assert tx(dut) == 1, "TX must idle high in reset"
    dut.rst_n.value = 1

    dut._log.info("Test project behavior")

    # Wait for the start bit
    for _ in range(10):
        await ClockCycles(dut.clk, 1)
        if tx(dut) == 0:
            break
    else:
        assert False, "no start bit after reset"

    # Sample in the middle of each bit: start, 8 data bits LSB first, stop
    await ClockCycles(dut.clk, CLKS_PER_BIT // 2)
    assert tx(dut) == 0, "start bit"
    byte = 0
    for i in range(8):
        await ClockCycles(dut.clk, CLKS_PER_BIT)
        byte |= tx(dut) << i
    await ClockCycles(dut.clk, CLKS_PER_BIT)
    assert tx(dut) == 1, "stop bit"

    assert byte == 0xA5, f"received {byte:#04x}"
