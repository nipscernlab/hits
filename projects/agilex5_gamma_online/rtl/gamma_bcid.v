// One channel: the BCID counter and the table of the orbit. The first cycle out of reset is BCID 0.
// Table word (hexadecimal, one per BCID, written by tools/gamma_hdl.py): bits 5..0 the class of the moving average, bit 6 the
// BC is the peak of a filled bunch, bit 7 the same bit DELTA BCs earlier (the output of the filters is zero unless the BC it estimates,
// DELTA BCs before the newest sample, is filled), bit 8 the BC is a gap BC (the statistics of the stretches), bit 9 = bit 6 (used by the
// 8 channels, where it travels with d). Registered read: the word of the next BCID is read one cycle ahead.
module gamma_bcid #(
    parameter NBC = 3564,
    parameter TAB = "gamma_tabela.hex"
) (
    input             clk,
    input             rst,
    output reg [11:0] bcid,
    output      [5:0] classe,
    output            cheio,
    output            cheio_delta,
    output            gap
);
    reg [9:0] rom [0:NBC-1];
    initial $readmemh(TAB, rom);

    wire [11:0] prox = (bcid == NBC - 1) ? 12'd0 : bcid + 12'd1;
    reg   [9:0] e_at;

    always @(posedge clk) begin
        if (rst) begin
            bcid <= 12'd0;
            e_at <= rom[0];
        end else begin
            bcid <= prox;
            e_at <= rom[prox];
        end
    end

    assign classe      = e_at[5:0];
    assign cheio       = e_at[6];
    assign cheio_delta = e_at[7];
    assign gap         = e_at[8];
endmodule
