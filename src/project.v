/*
 * Copyright (c) 2026 Kaarlo
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_kaarlo_kairos (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);
  reg [7:0] sw_meta, sw;
  always @(posedge clk) begin
    sw_meta <= ui_in;
    sw      <= sw_meta;
  end

  wire tx, ready;
  uart_tx #(.CLKS_PER_BIT(521)) u_tx (
    .clk(clk), .rst_n(rst_n),
    .data(sw), .valid(1'b1), .ready(ready), .tx(tx)
  );

  // All output pins must be assigned. If not used, assign to 0.
  assign uo_out  = {3'b000, tx, 4'b0000};
  assign uio_out = 8'h00;
  assign uio_oe  = 8'h00;

  // List all unused inputs to prevent warnings
  wire _unused = &{ena, uio_in, ready, 1'b0};

endmodule

// Fixed-function 8N1 UART transmitter. CLKS_PER_BIT = f_clk / baud.
module uart_tx #(
    parameter CLKS_PER_BIT = 521          // 60 MHz / 115200 = 520.8
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] data,
    input  wire       valid,              // host has a byte for us
    output wire       ready,              // we can take it this cycle
    output reg        tx
);
  localparam CW = $clog2(CLKS_PER_BIT);
  reg [CW-1:0] baud_cnt;                  // clocks left in current bit
  reg [3:0]    bit_idx;                   // 0 = start, 1..8 = data, 9 = stop
  reg [7:0]    shreg;
  reg          busy;

  assign ready = !busy;

  always @(posedge clk) begin
    if (!rst_n) begin
      tx <= 1'b1;                         // idle line is high
      busy <= 1'b0;
      baud_cnt <= 0;
      bit_idx <= 0;
      shreg <= 0;
    end else if (!busy) begin
      if (valid) begin                    // handshake: valid && ready
        shreg    <= data;
        busy     <= 1'b1;
        tx       <= 1'b0;                 // start bit
        bit_idx  <= 0;
        baud_cnt <= CLKS_PER_BIT - 1;
      end
    end else if (baud_cnt != 0) begin
      baud_cnt <= baud_cnt - 1'b1;
    end else begin                        // end of a bit period
      baud_cnt <= CLKS_PER_BIT - 1;
      bit_idx  <= bit_idx + 1'b1;
      if (bit_idx < 8) begin              // next: data bit bit_idx (LSB first)
        tx    <= shreg[0];
        shreg <= shreg >> 1;
      end else if (bit_idx == 8) begin
        tx <= 1'b1;                       // stop bit
      end else begin
        busy <= 1'b0;                     // stop bit finished
      end
    end
  end
endmodule
