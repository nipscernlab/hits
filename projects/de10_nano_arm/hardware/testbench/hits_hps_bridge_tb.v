`timescale 1ns/100ps

// hits_hps_bridge_tb: the bridge from the PIO of the ARM to the configuration bus,
// with the real registers (rtl/hits/hits_cfg.v). It imitates the ARM: the word changes
// on a 50 MHz clock, out of phase with the 40 MHz of HITS, as on the board.
//
// Checks: each write of the ARM gives exactly one pulse of wr; the registers get the
// values written; holding STROBE at 1 does not repeat the write; a word with
// STROBE = 0 writes nothing; the address follows the word.
//
// Run from the root of the repository:
//   iverilog -g2005 -o tb.vvp projects/de10_nano_arm/hardware/testbench/hits_hps_bridge_tb.v projects/de10_nano_arm/hardware/hits_hps_bridge.v rtl/hits/hits_cfg.v
//   vvp tb.vvp
module hits_hps_bridge_tb;

	reg clk40 = 1'b0, clk50 = 1'b0;
	always #12.5 clk40 = ~clk40;
	always #10.0 clk50 = ~clk50;

	reg [31:0] pio = 32'd18815;     // led_pio at power-up (resetValue in soc_system.qsys)

	wire [3:0] addr;
	wire [15:0] wdata, rdata;
	wire wr, rd;

	hits_hps_bridge bridge (.clk(clk40), .pio(pio), .addr(addr), .wdata(wdata), .wr(wr), .rd(rd));

	wire core_rst;
	wire [15:0] occupancy;
	wire [12:0] offset;

	hits_cfg cfg (
		.clk(clk40), .rst(1'b0),
		.addr(addr), .wdata(wdata), .wr(wr), .rd(rd), .rdata(rdata),
		.core_rst(core_rst), .occupancy(occupancy), .offset(offset),
		.occ_bypass(), .train_active(), .orbit_last(), .phase0(), .sigma_k(),
		.mem_we(), .mem_sel(), .mem_addr(), .mem_wdata());

	integer pulses = 0, errors = 0;
	always @(posedge clk40) begin
		if (wr === 1'b1) pulses = pulses + 1;
		if (wr === 1'bx) begin
			if (errors < 5) $display("FAILED: wr is undefined (x) at t = %0t", $time);
			errors = errors + 1;
		end
	end

	function [31:0] word(input [3:0] a, input [15:0] v, input s);
		word = {11'd0, s, a, v};
	endfunction

	task arm_put(input [31:0] w);           // one word, held for 1 us
		begin
			@(posedge clk50); #3 pio = w;
			#1000;
		end
	endtask

	task arm_write(input [3:0] a, input [15:0] v);
		begin
			arm_put(word(a, v, 1'b1));
			arm_put(word(a, v, 1'b0));
		end
	endtask

	task check(input cond, input [8*64:1] msg);
		if (cond !== 1'b1) begin
			$display("FAILED: %0s", msg);
			errors = errors + 1;
		end
	endtask

	initial begin
		#2000;
		check(pulses == 0, "a write happened with the power-up value of the PIO");

		arm_write(4'd4, 16'd146);
		check(offset == 13'd146, "PEDESTAL is not 146");
		check(pulses == 1, "the write of PEDESTAL did not give one pulse of wr");

		arm_write(4'd3, 16'd32768);
		check(occupancy == 16'd32768, "OCCUPANCY is not 32768");
		check(pulses == 2, "the write of OCCUPANCY did not give one pulse of wr");

		arm_write(4'd2, 16'd0);
		check(core_rst == 1'b1, "RUN = 0 did not hold the simulator");
		arm_write(4'd2, 16'd1);
		check(core_rst == 1'b0, "RUN = 1 did not release the simulator");
		check(pulses == 4, "the writes of RUN did not give one pulse each");

		arm_put(word(4'd3, 16'd1000, 1'b1));    // STROBE held at 1
		#20000;
		check(pulses == 5, "STROBE held at 1 repeated the write");
		check(occupancy == 16'd1000, "OCCUPANCY is not 1000");
		arm_put(word(4'd3, 16'd1000, 1'b0));

		arm_put(word(4'd4, 16'd99, 1'b0));      // STROBE = 0
		check(pulses == 5, "a word with STROBE = 0 wrote");
		check(offset == 13'd146, "a word with STROBE = 0 changed PEDESTAL");

		arm_put(word(4'd0, 16'd0, 1'b0));
		check(addr == 4'd0, "the address did not follow the word");
		check(rdata == 16'h4854, "the read of ID is not 0x4854");

		arm_write(4'd4, -16'sd4);
		check(offset == 13'h1FFC, "PEDESTAL -4 is not 0x1FFC");
		check(pulses == 6, "the last write did not give one pulse of wr");

		if (errors == 0) $display("PASSED: 6 writes, 6 pulses, every value right");
		else             $display("%0d check(s) failed", errors);
		$finish;
	end

endmodule
