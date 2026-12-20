// The gamma online filter: the system of 8 channels, M = 26 (written by tools/gamma_hdl.py; do not edit by hand).
// clk: the clock of the samples, one sample x a cycle, channel 0 to 7 in turn; the first cycle out of rst is channel 0 of BCID 0.
// clks: the clock of SAPHO.
module gamma_sistema8 (
    input                    clk,
    input                    rst,
    input                    clks,
    input                    rsts,
    input           [14:0] x,
    output signed   [19:0] d,
    output             [2:0] d_slot,
    output                   d_valido,
    output signed   [28:0] ya,
    output signed   [29:0] yb,
    output             [2:0] y_slot,
    output                   y_valido,
    output             [2:0] canal,
    output                   aceito_0,
    output                   aceito_2,
    output                   aceito_3,
    output            [31:0] sout,
    output             [1:0] sout_en
);
    wire  [2:0] slot;
    wire [11:0] bcid;
    wire  [5:0] classe;
    wire        cheio_delta;
    wire  [1:0] tipo;
    wire        toma_0, toma_2, toma_3;
    wire [4:0] ck;
    wire [159:0] palavras;
    wire [31:0] tdado;
    wire  [1:0] req_in;
    wire        rdempty;
    wire [22:0] fq;

    gamma_bcid8 #(.N(8), .NBC(3564), .TAB("gamma_tabela.hex"), .E0(10'h13c)) orbita (
        .clk(clk), .rst(rst), .slot(slot), .bcid(bcid), .classe(classe), .cheio_delta(cheio_delta), .tipo(tipo));

    gamma_canais8 #(.N(8), .M(26), .WX(15), .WW(18), .QA(15), .QB(14), .WYA(29), .WYB(30),
                  .P_JANELA(3445), .SEMENTE(0), .NBC(3564), .INIT("gamma_media8.hex"), .WSP(22),
                  .WQP(42), .K(32), .NG(327)) canais (
        .clk(clk), .rst(rst), .clks(clks), .rsts(rsts), .x(x), .slot(slot), .bcid(bcid), .classe(classe), .cheio_delta(cheio_delta),
        .tipo(tipo), .toma_0(toma_0), .toma_dado0(tdado[0]), .valeu_0(aceito_0), .toma_2(toma_2), .valeu_2(aceito_2), .toma_3(toma_3),
        .valeu_3(aceito_3), .sout(sout), .sout_en(sout_en), .palavras(palavras), .rdreq(req_in[0]), .rdempty(rdempty), .fq(fq),
        .canal(canal), .d(d), .d_slot(d_slot), .d_valido(d_valido), .ya(ya), .yb(yb), .y_slot(y_slot), .y_valido(y_valido));

    gamma_sapho8 sapho (
        .clk(clks), .rst(rsts), .out(sout), .out_en(sout_en), .toma_0(toma_0), .valeu_0(aceito_0), .toma_2(toma_2), .valeu_2(aceito_2),
        .toma_3(toma_3), .valeu_3(aceito_3),
        .cade_5(ck[0]), .taqui_5(~ck[0]), .cade_dado_5(palavras[0 +: 32]),
        .cade_6(ck[1]), .taqui_6(~ck[1]), .cade_dado_6(palavras[32 +: 32]),
        .cade_7(ck[2]), .taqui_7(~ck[2]), .cade_dado_7(palavras[64 +: 32]),
        .cade_8(ck[3]), .taqui_8(~ck[3]), .cade_dado_8(palavras[96 +: 32]),
        .cade_9(ck[4]), .taqui_9(~ck[4]), .cade_dado_9(palavras[128 +: 32]),
        .in(req_in[1] ? {31'd0, rdempty} : {9'd0, fq}), .req_in(req_in),
        .toma_dado(tdado));
endmodule
