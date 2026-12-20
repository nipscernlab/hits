// The gamma online filter: the system of one channel, M = 26 (written by tools/gamma_hdl.py; do not edit by hand).
// clk: the clock of the samples, one sample x a cycle, the first cycle out of rst is BCID 0. clks: the clock of SAPHO.
module gamma_sistema (
    input                    clk,
    input                    rst,
    input                    clks,
    input                    rsts,
    input           [14:0] x,
    output signed   [19:0] d,
    output signed   [28:0] ya,
    output signed   [29:0] yb,
    output            [11:0] bcid,
    output                   aceito_0,
    output                   aceito_2,
    output            [31:0] sout,
    output                   sout_en
);
    wire  [5:0] classe;
    wire        cheio, cheio_delta, gap;
    wire        toma_0, toma_2;
    wire [4:0] ck;
    wire [159:0] palavras;
    wire  [0:0] sen;
    wire [31:0] tdado;
    wire  [1:0] req_in;
    wire        rdempty;
    wire [22:0] fq;
    assign sout_en = sen[0];

    gamma_bcid #(.NBC(3564), .TAB("gamma_tabela.hex")) orbita (
        .clk(clk), .rst(rst), .bcid(bcid), .classe(classe), .cheio(cheio), .cheio_delta(cheio_delta), .gap(gap));

    gamma_canal #(.M(26), .WX(15), .WW(18), .QA(15), .QB(14), .WYA(29), .WYB(30), .P_JANELA(3445),
                .WSP(22), .WQP(42), .K(32), .NG(327), .SEMENTE(0), .NBC(3564),
                .INIT("gamma_media.hex")) canal (
        .clk(clk), .rst(rst), .clks(clks), .rsts(rsts), .x(x), .bcid(bcid), .classe(classe), .cheio(cheio),
        .cheio_delta(cheio_delta), .gap(gap), .toma_0(toma_0), .toma_dado0(tdado[0]), .valeu_0(aceito_0), .toma_2(toma_2),
        .valeu_2(aceito_2), .sout(sout), .sout_en(sout_en), .palavras(palavras), .rdreq(req_in[0]), .rdempty(rdempty), .fq(fq),
        .d(d), .ya(ya), .yb(yb));

    gamma_sapho sapho (
        .clk(clks), .rst(rsts), .out(sout), .out_en(sen), .toma_0(toma_0), .valeu_0(aceito_0), .toma_2(toma_2), .valeu_2(aceito_2),
        .cade_5(ck[0]), .taqui_5(~ck[0]), .cade_dado_5(palavras[0 +: 32]),
        .cade_6(ck[1]), .taqui_6(~ck[1]), .cade_dado_6(palavras[32 +: 32]),
        .cade_7(ck[2]), .taqui_7(~ck[2]), .cade_dado_7(palavras[64 +: 32]),
        .cade_8(ck[3]), .taqui_8(~ck[3]), .cade_dado_8(palavras[96 +: 32]),
        .cade_9(ck[4]), .taqui_9(~ck[4]), .cade_dado_9(palavras[128 +: 32]),
        .in(req_in[1] ? {31'd0, rdempty} : {9'd0, fq}), .req_in(req_in),
        .toma_dado(tdado));
endmodule
