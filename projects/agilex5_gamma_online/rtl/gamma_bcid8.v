// 8 channels: the slot and BCID counters and the table of the orbit, one for all channels.
// One sample a cycle, channel (slot) 0 to N - 1 in turn; the first cycle out of reset is slot 0 of BCID 0. Table word as in gamma_bcid:
// bits 5..0 the class, bit 6 the BC is the peak of a filled bunch, bit 7 the same bit DELTA BCs earlier, bit 8 the BC is a gap BC, bit 9
// = bit 6. tipo = bits 9..8 ({cheio, gap}) goes with d through gamma_avrg_cl8 to the statistics of the stretches.
// The table is a ROM in M20K (in logic it took ~1 070 ALMs and was the longest path at 320 MHz): its address is a
// register (the next BCID, kept with the counter), the word of the next BCID is read in slot N - 2 and enters e_at in slot N - 1, the
// same edge as when the table was read straight into e_at, so the outputs are the same cycle by cycle. The reset does not read the ROM:
// the word of BCID 0 comes as a parameter (E0, written by the generator).
module gamma_bcid8 #(
    parameter N   = 8,
    parameter NBC = 3564,
    parameter TAB = "gamma_tabela.hex",
    parameter [9:0] E0 = 10'd0          // the word of BCID 0 (no meaningful default: the generator writes it; the simulation checks it)
) (
    input              clk,
    input              rst,
    output reg   [2:0] slot,
    output reg  [11:0] bcid,
    output       [5:0] classe,
    output             cheio_delta,
    output       [1:0] tipo
);
    (* ramstyle = "M20K" *) reg [9:0] rom [0:NBC-1];
    initial begin
        $readmemh(TAB, rom);
        // synthesis translate_off
        if (rom[0] !== E0) begin
            $display("gamma_bcid8: E0 = %h is not the word of BCID 0 in %s (%h)", E0, TAB, rom[0]);
            $finish;
        end
        // synthesis translate_on
    end

    // checks at elaboration: the slot is 3 bits, and the word of the next BCID is read one cycle before slot N - 1 (N = 1 would lag a BCID)
    generate
        if (N < 2 || N > 8) begin : erro_n
            gamma_erro_bcid8_quer_n_de_2_a_8 erro ();
        end
    endgenerate

    reg  [11:0] bprox;                   // the next BCID
    reg   [9:0] lido;                    // the word of bprox, read in slot N - 2
    reg   [9:0] e_at;

    always @(posedge clk) lido <= rom[bprox];

    always @(posedge clk) begin
        if (rst) begin
            slot  <= 3'd0;
            bcid  <= 12'd0;
            bprox <= 12'd1;
            e_at  <= E0;
        end else if (slot == N - 1) begin
            slot  <= 3'd0;
            bcid  <= bprox;
            bprox <= (bprox == NBC - 1) ? 12'd0 : bprox + 12'd1;
            e_at  <= lido;
        end else begin
            slot  <= slot + 3'd1;
        end
    end

    assign classe      = e_at[5:0];
    assign cheio_delta = e_at[7];
    assign tipo        = e_at[9:8];
endmodule
