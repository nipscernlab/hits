`timescale 1ns/100ps

// hits_hps_bridge: from the 32-bit PIO the ARM writes to the configuration bus of
// HITS (rtl/hits/hits_cfg.v). One word of the PIO carries one write of the bus:
//   bits 15 to 0  VALUE, bits 19 to 16 ADDRESS, bit 20 STROBE, bits 31 to 21 zero.
// The write happens when STROBE goes from 0 to 1, so the ARM writes two words: the
// address and the value with STROBE = 1, then the same with STROBE = 0, each held
// for at least 1 us. The value of the PIO at power-up has STROBE = 0: no write.
module hits_hps_bridge (
	input clk,            // 40 MHz, the clock of HITS
	input [31:0] pio,     // the word the ARM writes, in the 50 MHz domain
	output [3:0] addr,    // to hits_cfg
	output [15:0] wdata,
	output wr,
	output rd
);

// the ARM only writes: there is no PIO to bring a read back
assign rd = 1'b0;

// Clock-domain crossing: each bit goes through two flip-flops of clk, and the word is
// taken (pio_q) only when it is the same on two consecutive cycles, so a word that
// changes between edges never shows a mix of old and new bits. The path into pio_s1
// is not timed (DE10_NANO_SOC_GHRD.sdc).
reg [20:0] pio_s1 = 21'd0, pio_s2 = 21'd0, pio_s3 = 21'd0, pio_q = 21'd0;
always @(posedge clk) begin
	pio_s1 <= pio[20:0];
	pio_s2 <= pio_s1;
	pio_s3 <= pio_s2;
	if (pio_s2 == pio_s3)
		pio_q <= pio_s3;
end

// address and value follow the word all the time, not only during a write
assign addr  = pio_q[19:16];
assign wdata = pio_q[15:0];

// wr: one cycle, when the STROBE of the word taken rises
wire strobe = pio_q[20];
reg strobe_prev = 1'b0;
always @(posedge clk)
	strobe_prev <= strobe;
assign wr = strobe & ~strobe_prev;

endmodule
