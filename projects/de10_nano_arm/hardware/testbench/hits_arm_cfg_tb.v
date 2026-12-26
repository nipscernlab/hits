`timescale 1ns/100ps

// hits_arm_cfg_tb: what the ARM and KEY0 do to the simulator of the board, with the
// real registers (rtl/hits/hits_cfg.v). The word changes on a 50 MHz clock, out of
// phase with the 40 MHz of HITS, as on the board.
//
// Checks: the power-up values; the writes of occupancy and pedestal; the LEDs; RUN = 0
// holds the simulator and RUN = 1 releases it; KEY0 resets the simulator and does not
// erase what the ARM wrote.
//
// Run from the root of the repository:
//   iverilog -g2005 -o tb.vvp projects/de10_nano_arm/hardware/testbench/hits_arm_cfg_tb.v projects/de10_nano_arm/hardware/hits_arm_cfg.v projects/de10_nano_arm/hardware/hits_hps_bridge.v rtl/hits/hits_cfg.v
//   vvp tb.vvp
module hits_arm_cfg_tb;

	reg clk40 = 1'b0, clk50 = 1'b0;
	always #12.5 clk40 = ~clk40;
	always #10.0 clk50 = ~clk50;

	reg [31:0] pio = 32'd18815;     // led_pio at power-up (resetValue in soc_system.qsys)
	reg key0 = 1'b0;                // 1 = KEY0 pressed (rst_40 of the top)

	wire [15:0] occupancy;
	wire signed [12:0] offset;
	wire sim_rst;
	wire [6:0] leds;

	hits_arm_cfg dut (.clk(clk40), .rst_sim(key0), .pio(pio),
	                  .occupancy(occupancy), .offset(offset), .sim_rst(sim_rst), .leds(leds));

	integer errors = 0;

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
		check(occupancy == 16'd32768, "at power-up the occupancy is not 32768");
		check(offset == 13'sd146, "at power-up the pedestal is not 146");
		check(sim_rst == 1'b0, "at power-up the simulator is held in reset");
		check(leds == 7'b1000000, "with occupancy 32768 only LED7 should be on");

		arm_write(4'd3, 16'd16384);
		check(occupancy == 16'd16384, "OCCUPANCY is not 16384");
		check(leds == 7'b0100000, "with occupancy 16384 only LED6 should be on");

		arm_write(4'd4, -16'sd4);
		check(offset == -13'sd4, "PEDESTAL is not -4");

		arm_write(4'd2, 16'd0);
		check(sim_rst == 1'b1, "RUN = 0 did not hold the simulator in reset");
		arm_write(4'd2, 16'd1);
		check(sim_rst == 1'b0, "RUN = 1 did not release the simulator");

		@(posedge clk40); #1 key0 = 1'b1;
		#200;
		check(sim_rst == 1'b1, "KEY0 did not reset the simulator");
		@(posedge clk40); #1 key0 = 1'b0;
		#200;
		check(sim_rst == 1'b0, "the simulator stayed in reset after KEY0");
		check(occupancy == 16'd16384, "KEY0 erased the OCCUPANCY the ARM wrote");
		check(offset == -13'sd4, "KEY0 erased the PEDESTAL the ARM wrote");

		arm_write(4'd3, 16'd65530);
		check(leds == 7'b1111111, "with occupancy 65530 the 7 LEDs should be on");

		if (errors == 0) $display("PASSED: power-up values, 5 writes, LEDs, RUN and KEY0");
		else             $display("%0d check(s) failed", errors);
		$finish;
	end

endmodule
