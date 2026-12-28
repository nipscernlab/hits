// pzc_tb.v -- testbench of the PZC of the board with the ARM, alone
// (projects/de10_nano_arm/hardware/reconstruction/pzc/pzc_ped_track.v), for the
// regression build `pzc`. The simulator is not compiled: the input is a synthetic
// sequence made here, so the build checks the PZC and nothing else.
//
// The sequence uses integers only (no real, no $dist_*), so the VCD is the same
// on every platform:
//   - bunch-train mask, 3564 BC per orbit: trains of 48 filled BC with 8 empty
//     between them, 3 trains per batch, 38 empty between batches, and the end of
//     the orbit empty from BC 3443 (a synthetic pattern, not the LHC fill);
//   - pedestal 100 ADC, with a step of +25 ADC in the middle of the run;
//   - noise: the sum of four 8-bit uniforms of an xorshift32, sigma about 3 ADC;
//   - pulses in filled BC (1 in 32): a fast part (three first-order stages,
//     tau of about 3.5 BC) and two slow negative poles, 1936 BC (89 %) and
//     664 BC (11 %), that take the area of the pulse back to zero, as an
//     AC-coupled shaper does; 1 pulse in 256 is large (about 400 ADC at peak).
// The PZC runs with the parameters of the board: NBITS_OUT 29 and the default
// M_FACTOR (1935). The VCD holds the inputs and outputs of the PZC, cycle by cycle.
// Compiled with -DTB_31_GAPS the empty BC between batches are 31, not 46, and the
// PZC is built for "hllhc", a scheme with no longer gap besides the abort gap
// (build pzc_31_gaps, issue #67).
// Compiled with -DPZC_TB_TEXT it also writes pzc_tb.txt (bt_mask in io_out
// pedestal per cycle), to check the run against a model of the module.
`timescale 1ns/100ps
module pzc_tb;
    localparam ORBIT    = 3564;
    localparam N_ORBITS = 6;
    localparam N_CYCLES = ORBIT * N_ORBITS;
    localparam Q        = 16;                    // fraction bits of the pulse filters
`ifdef TB_31_GAPS
    localparam EXTRA = 23;                       // empty BC after the 8 that end a batch: gaps of 31
    localparam COLLISION_TYPE = "hllhc";
`else
    localparam EXTRA = 38;                       // gaps of 46
    localparam COLLISION_TYPE = "2017";
`endif

    reg clk = 1'b0, rst = 1'b1;
    reg bt_mask = 1'b0;
    reg signed [11:0] in = 12'sd0;
    wire signed [28:0] io_out;
    wire signed [11:0] pedestal;

    pzc_ped_track #(.NBITS_IN(12), .NBITS_OUT(29), .COLLISION_TYPE(COLLISION_TYPE)) dut (
        .clk(clk), .rst(rst), .bt_mask_out(bt_mask), .in(in),
        .pedestal(pedestal), .io_out(io_out)
    );

    reg mask_mem [0:ORBIT-1];
    reg [31:0] x = 32'd2463534242;               // xorshift32 state
    reg signed [63:0] f1 = 0, f2 = 0, f3 = 0, s1 = 0, s2 = 0, amp = 0;
    integer i, p, t, k, b0, b1, b2, b3, noise, v, ft;

    task step_rng;
        begin
            x = x ^ (x << 13);
            x = x ^ (x >> 17);
            x = x ^ (x << 5);
        end
    endtask

    always #12.5 clk = ~clk;

    initial begin
        for (i = 0; i < ORBIT; i = i + 1) mask_mem[i] = 1'b0;
        p = 50;
        while (p < 3443 - 200) begin
            for (t = 0; t < 3; t = t + 1) begin
                for (k = 0; k < 48; k = k + 1) mask_mem[p + k] = 1'b1;
                p = p + 56;
            end
            p = p + EXTRA;
        end
`ifdef PZC_TB_TEXT
        ft = $fopen("pzc_tb.txt", "w");
`endif
        $dumpfile("pzc_tb.vcd");
        $dumpvars(0, rst, bt_mask, in, io_out, pedestal);
        // reset released on a falling edge; inputs change on falling edges
        @(negedge clk) rst = 1'b0;
        for (i = 0; i < N_CYCLES; i = i + 1) begin
            bt_mask = mask_mem[i % ORBIT];
            // pulse of this BC
            step_rng;
            amp = 0;
            if (bt_mask && x[4:0] == 5'd0)
                amp = (x[7:5] == 3'd0) ? 64'sd8000 : $signed({54'd0, x[17:8]});
            f1 = f1 - (f1 >>> 2) + ((amp <<< Q) >>> 2);
            f2 = f2 - (f2 >>> 2) + (f1 >>> 2);
            f3 = f3 - (f3 >>> 2) + (f2 >>> 2);
            s1 = s1 - s1 / 1936 + ((amp <<< Q) * 89 / 100) / 1936;
            s2 = s2 - s2 / 664  + ((amp <<< Q) * 11 / 100) / 664;
            // noise
            step_rng;
            b0 = x[7:0]; b1 = x[15:8]; b2 = x[23:16]; b3 = x[31:24];
            noise = (b0 + b1 + b2 + b3 - 510) / 49;
            v = 100 + ((i >= N_CYCLES / 2) ? 25 : 0) + noise + ((f3 - s1 - s2) >>> Q);
            if (v < 0)    v = 0;
            if (v > 2047) v = 2047;
            in = v;
`ifdef PZC_TB_TEXT
            #1 $fdisplay(ft, "%0d %0d %0d %0d", bt_mask, in, io_out, pedestal);
`endif
            @(negedge clk);
        end
`ifdef PZC_TB_TEXT
        $fclose(ft);
`endif
        $finish;
    end
endmodule
