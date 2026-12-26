`timescale 1ns/100ps

// hits_arm_cfg: the ARM configures HITS through the configuration bus. It joins the
// bridge of the PIO (hits_hps_bridge) to the registers (rtl/hits/hits_cfg.v) and gives
// the simulator its occupancy, its pedestal and its reset. KEY0 resets the simulator
// only, never the registers: what the ARM wrote stays.
//
// The simulator of this board is hits_reco, which has no port for the rest of the bus:
// the registers MODE, ORBIT_LEN, PHASE0, SIGMA and the vectors have no effect here yet.
module hits_arm_cfg (
	input clk,                  // 40 MHz, the clock of HITS
	input rst_sim,              // the reset of KEY0 (rst_40 of the top), 1 = reset
	input [31:0] pio,           // the word the ARM writes
	output [15:0] occupancy,    // to the simulator
	output signed [12:0] offset,
	output sim_rst,             // the reset of the simulator
	output [6:0] leds           // LED7 to LED1
);

wire [3:0] addr;
wire [15:0] wdata;
wire wr, rd;

hits_hps_bridge bridge (
	.clk(clk),
	.pio(pio),
	.addr(addr),
	.wdata(wdata),
	.wr(wr),
	.rd(rd)
);

wire core_rst;   // 1 while RUN = 0

// Power-up: occupancy 32768 (50%) and pedestal 146, the point of board_reference.csv.
// rst stays at 0: with KEY0 there, the button would erase what the ARM wrote.
hits_cfg #(
	.OCCUPANCY_INIT(16'd32768),
	.PEDESTAL_INIT(13'd146)
) cfg (
	.clk(clk),
	.rst(1'b0),
	.addr(addr),
	.wdata(wdata),
	.wr(wr),
	.rd(rd),
	.rdata(),
	.core_rst(core_rst),
	.occupancy(occupancy),
	.offset(offset),
	// not used by hits_reco
	.occ_bypass(),
	.train_active(),
	.orbit_last(),
	.phase0(),
	.sigma_k(),
	.mem_we(),
	.mem_sel(),
	.mem_addr(),
	.mem_wdata()
);

// the simulator restarts with KEY0 pressed or with RUN = 0
assign sim_rst = rst_sim | core_rst;

// the LEDs show the top 7 bits of the occupancy
assign leds = occupancy[15:9];

endmodule
