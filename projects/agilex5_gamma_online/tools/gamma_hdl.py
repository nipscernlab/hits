# -*- coding: utf-8 -*-
"""The generated part of the Verilog of the gamma online filter: for one pulse, the top of one channel (gamma_sistema.v) or of 8 channels
(gamma_sistema8.v), with the BCID counter, the circuit and the SAPHO processor of the yanc, every link wired; the same top between
registers for Quartus (gamma_topo*.v); the table of the orbit and the start of the mean per class; gamma_par.json, the parameters for
the testbench and the check. The fixed modules are in rtl/.

    escreve(pasta, c, larguras, semente, n_proc, n_orb=100)             one channel
    escreve8(pasta, c, medias, semente, n_proc, n=8, n_orb=100, larguras=None)   N channels
        c         the case (case.json): M, QA, QB, the class and the filled bit of each BCID, the offsets of the
                  window (the last one is DELTA), the width of the ADC and, for SEMENTE = 0, the start of the mean (media0).
        larguras  the widths of the sums: dict(Sp, Qp) in bits with sign (the largest of the model plus one bit).
        semente   1 the start on the board (the sample itself for two orbits), 0 the memory loaded from the .hex (the simulation, as the model).
        n_proc    the name of the processor module (the name of the C± file).
        medias    8 channels: the start of the mean of each channel (64 words each).
        n_orb     orbits of stretches per block, written to gamma_par.json for the check: the same n_orb given to
                  gera_programa.programa (the program has it).

Table of the orbit (tabela): one word of 10 bits per BCID, bits 5..0 the class, 6 the peak of a filled bunch, 7 the same DELTA BCs
earlier, 8 a gap BC, 9 = bit 6.
SAPHO sees: the links 5 to 9 (the overflow bit, Sp and Qp, always offered: taqui = ~cade; read with no synchronizer after the last
request of a block, when the sums are still: gamma_trechos.v), in(0)
the FIFO of the stretches and in(1) its empty flag (docs/peripherals.md of the yanc), toma(0, zera), toma(2) (and toma(3) with 8
channels), out(0) the weights (and out(1) the channel).
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gamma_programa as GPR  # noqa: E402

NBC, WW, KT = 3564, 18, GPR.K_TRECHO
NLINKS = 5                                         # the overflow bit, Sp hi, Sp lo, Qp hi, Qp lo


def clog2(n):
    return max(1, (n - 1).bit_length())


def janela(cheio, delta):
    """the BCID at which the filters start to see the longest gap: the BC after the last filled one before it, plus delta."""
    ch = [bool(x) for x in cheio]
    melhor, ini = -1, 0
    for n in range(NBC):
        if not ch[n] and ch[n - 1]:
            g = 0
            while not ch[(n + g) % NBC]:
                g += 1
            if g > melhor:
                melhor, ini = g, n
    return (ini + delta) % NBC, melhor


def comum(pasta, c, larguras):
    """what one channel and 8 channels share: the derived widths, the window of the weights, the table of the orbit."""
    M, QA, QB, WX = c["k"]["M"], c["QA"], c["QB"], c["adc_bits"]
    WD = WX + 5
    delta = int(c["off"][-1])
    assert c["off"] == list(range(delta - M + 1, delta + 1)) and delta >= 0
    cheio, cl = c["cheio"], c["classe"]
    pj, gmax = janela(cheio, delta)
    gp = GPR.gap_da_orbita(cheio)
    os.makedirs(pasta, exist_ok=True)
    palavra = lambda b: (int(cl[b]) | (int(bool(cheio[b])) << 6) | (int(bool(cheio[(b - delta) % NBC])) << 7) |  # noqa: E731
                         (int(bool(gp[b])) << 8) | (int(bool(cheio[b])) << 9))
    with open(os.path.join(pasta, "gamma_tabela.hex"), "w", newline="\n") as f:
        for b in range(NBC):
            f.write("%03x\n" % palavra(b))
    lg = dict(Sp=26, Qp=44)
    lg.update({s: v for s, v in (larguras or {}).items() if s in lg})
    return dict(M=M, QA=QA, QB=QB, WX=WX, WD=WD, WYA=WD + WW + clog2(M) + 1 - QA, WYB=WD + WW + clog2(M) + 1 - QB, P_JANELA=pj,
                gap_longo=gmax, delta=delta, larguras=lg, K=KT, NG=sum(1 for x in gp if x), E0=palavra(0))


def links(WD):
    lk = [f"        .cade_{5 + k}(ck[{k}]), .taqui_{5 + k}(~ck[{k}]), .cade_dado_{5 + k}(palavras[{32 * k} +: 32])," for k in range(NLINKS)]
    lk.append(f"        .in(req_in[1] ? {{31'd0, rdempty}} : {{{29 - WD}'d0, fq}}), .req_in(req_in),")
    return "\n".join(lk)


def escreve(pasta, c, larguras, semente, n_proc, n_orb=100):
    p = comum(pasta, c, larguras)
    M, WX, WD, WYA, WYB, lg = p["M"], p["WX"], p["WD"], p["WYA"], p["WYB"], p["larguras"]
    with open(os.path.join(pasta, "gamma_media.hex"), "w", newline="\n") as f:
        for v in c.get("media0", [0] * 64):
            f.write("%x\n" % int(v))
    par = dict(p, SEMENTE=semente, processador=n_proc, N_ORB=n_orb)
    par.pop("E0")                                     # the word of BCID 0 serves only gamma_bcid8
    json.dump(par, open(os.path.join(pasta, "gamma_par.json"), "w", newline="\n"), indent=1)
    v = f"""// The gamma online filter: the system of one channel, M = {M} (written by tools/gamma_hdl.py; do not edit by hand).
// clk: the clock of the samples, one sample x a cycle, the first cycle out of rst is BCID 0. clks: the clock of SAPHO.
module gamma_sistema (
    input                    clk,
    input                    rst,
    input                    clks,
    input                    rsts,
    input           [{WX - 1}:0] x,
    output signed   [{WD - 1}:0] d,
    output signed   [{WYA - 1}:0] ya,
    output signed   [{WYB - 1}:0] yb,
    output            [11:0] bcid,
    output                   aceito_0,
    output                   aceito_2,
    output            [31:0] sout,
    output                   sout_en
);
    wire  [5:0] classe;
    wire        cheio, cheio_delta, gap;
    wire        toma_0, toma_2;
    wire [{NLINKS - 1}:0] ck;
    wire [{NLINKS * 32 - 1}:0] palavras;
    wire  [0:0] sen;
    wire [31:0] tdado;
    wire  [1:0] req_in;
    wire        rdempty;
    wire [{WD + 2}:0] fq;
    assign sout_en = sen[0];

    gamma_bcid #(.NBC({NBC}), .TAB("gamma_tabela.hex")) orbita (
        .clk(clk), .rst(rst), .bcid(bcid), .classe(classe), .cheio(cheio), .cheio_delta(cheio_delta), .gap(gap));

    gamma_canal #(.M({M}), .WX({WX}), .WW({WW}), .QA({p['QA']}), .QB({p['QB']}), .WYA({WYA}), .WYB({WYB}), .P_JANELA({p['P_JANELA']}),
                .WSP({lg['Sp']}), .WQP({lg['Qp']}), .K({KT}), .NG({p['NG']}), .SEMENTE({semente}), .NBC({NBC}),
                .INIT("gamma_media.hex")) canal (
        .clk(clk), .rst(rst), .clks(clks), .rsts(rsts), .x(x), .bcid(bcid), .classe(classe), .cheio(cheio),
        .cheio_delta(cheio_delta), .gap(gap), .toma_0(toma_0), .toma_dado0(tdado[0]), .valeu_0(aceito_0), .toma_2(toma_2),
        .valeu_2(aceito_2), .sout(sout), .sout_en(sout_en), .palavras(palavras), .rdreq(req_in[0]), .rdempty(rdempty), .fq(fq),
        .d(d), .ya(ya), .yb(yb));

    {n_proc} sapho (
        .clk(clks), .rst(rsts), .out(sout), .out_en(sen), .toma_0(toma_0), .valeu_0(aceito_0), .toma_2(toma_2), .valeu_2(aceito_2),
{links(WD)}
        .toma_dado(tdado));
endmodule
"""
    open(os.path.join(pasta, "gamma_sistema.v"), "w", newline="\n").write(v)
    t = f"""// The gamma online filter: gamma_sistema between registers, only to measure resources and timing in Quartus (written by
// tools/gamma_hdl.py). The sample and the two outputs are registered here, so the path of the filters (the memory of the
// means, the subtraction, the products, the sum and the rounding) is timed against the clock of the samples.
module gamma_topo (
    input                    clk,
    input                    rst,
    input                    clks,
    input                    rsts,
    input           [{WX - 1}:0] x,
    output reg signed [{WYA - 1}:0] ya,
    output reg signed [{WYB - 1}:0] yb
);
    reg [{WX - 1}:0] xr;
    wire signed [{WYA - 1}:0] wa;
    wire signed [{WYB - 1}:0] wb;
    always @(posedge clk) begin
        xr <= x;
        ya <= wa;
        yb <= wb;
    end
    gamma_sistema s (.clk(clk), .rst(rst), .clks(clks), .rsts(rsts), .x(xr), .d(), .ya(wa), .yb(wb), .bcid(), .aceito_0(), .aceito_2(),
                   .sout(), .sout_en());
endmodule
"""
    open(os.path.join(pasta, "gamma_topo.v"), "w", newline="\n").write(t)
    return par


def escreve8(pasta, c, medias, semente, n_proc, n=8, n_orb=100, larguras=None):
    assert len(medias) == n
    p = comum(pasta, c, larguras)
    M, WX, WD, WYA, WYB, lg = p["M"], p["WX"], p["WD"], p["WYA"], p["WYB"], p["larguras"]
    with open(os.path.join(pasta, "gamma_media8.hex"), "w", newline="\n") as f:
        for m in medias:
            assert len(m) == 64
            for v in m:
                f.write("%x\n" % int(v))
    par = dict(p, N=n, SEMENTE=semente, processador=n_proc, LAT_D=5, N_ORB=n_orb)
    json.dump(par, open(os.path.join(pasta, "gamma_par.json"), "w", newline="\n"), indent=1)
    v = f"""// The gamma online filter: the system of {n} channels, M = {M} (written by tools/gamma_hdl.py; do not edit by hand).
// clk: the clock of the samples, one sample x a cycle, channel 0 to {n - 1} in turn; the first cycle out of rst is channel 0 of BCID 0.
// clks: the clock of SAPHO.
module gamma_sistema8 (
    input                    clk,
    input                    rst,
    input                    clks,
    input                    rsts,
    input           [{WX - 1}:0] x,
    output signed   [{WD - 1}:0] d,
    output             [2:0] d_slot,
    output                   d_valido,
    output signed   [{WYA - 1}:0] ya,
    output signed   [{WYB - 1}:0] yb,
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
    wire [{NLINKS - 1}:0] ck;
    wire [{NLINKS * 32 - 1}:0] palavras;
    wire [31:0] tdado;
    wire  [1:0] req_in;
    wire        rdempty;
    wire [{WD + 2}:0] fq;

    gamma_bcid8 #(.N({n}), .NBC({NBC}), .TAB("gamma_tabela.hex"), .E0(10'h{p['E0']:03x})) orbita (
        .clk(clk), .rst(rst), .slot(slot), .bcid(bcid), .classe(classe), .cheio_delta(cheio_delta), .tipo(tipo));

    gamma_canais8 #(.N({n}), .M({M}), .WX({WX}), .WW({WW}), .QA({p['QA']}), .QB({p['QB']}), .WYA({WYA}), .WYB({WYB}),
                  .P_JANELA({p['P_JANELA']}), .SEMENTE({semente}), .NBC({NBC}), .INIT("gamma_media8.hex"), .WSP({lg['Sp']}),
                  .WQP({lg['Qp']}), .K({KT}), .NG({p['NG']})) canais (
        .clk(clk), .rst(rst), .clks(clks), .rsts(rsts), .x(x), .slot(slot), .bcid(bcid), .classe(classe), .cheio_delta(cheio_delta),
        .tipo(tipo), .toma_0(toma_0), .toma_dado0(tdado[0]), .valeu_0(aceito_0), .toma_2(toma_2), .valeu_2(aceito_2), .toma_3(toma_3),
        .valeu_3(aceito_3), .sout(sout), .sout_en(sout_en), .palavras(palavras), .rdreq(req_in[0]), .rdempty(rdempty), .fq(fq),
        .canal(canal), .d(d), .d_slot(d_slot), .d_valido(d_valido), .ya(ya), .yb(yb), .y_slot(y_slot), .y_valido(y_valido));

    {n_proc} sapho (
        .clk(clks), .rst(rsts), .out(sout), .out_en(sout_en), .toma_0(toma_0), .valeu_0(aceito_0), .toma_2(toma_2), .valeu_2(aceito_2),
        .toma_3(toma_3), .valeu_3(aceito_3),
{links(WD)}
        .toma_dado(tdado));
endmodule
"""
    open(os.path.join(pasta, "gamma_sistema8.v"), "w", newline="\n").write(v)
    t = f"""// The gamma online filter: gamma_sistema8 between registers, only to measure resources and timing in Quartus (written by
// tools/gamma_hdl.py).
module gamma_topo8 (
    input                    clk,
    input                    rst,
    input                    clks,
    input                    rsts,
    input           [{WX - 1}:0] x,
    output reg signed [{WYA - 1}:0] ya,
    output reg signed [{WYB - 1}:0] yb
);
    reg [{WX - 1}:0] xr;
    wire signed [{WYA - 1}:0] wa;
    wire signed [{WYB - 1}:0] wb;
    always @(posedge clk) begin
        xr <= x;
        ya <= wa;
        yb <= wb;
    end
    gamma_sistema8 s (.clk(clk), .rst(rst), .clks(clks), .rsts(rsts), .x(xr), .d(), .d_slot(), .d_valido(), .ya(wa), .yb(wb),
                    .y_slot(), .y_valido(), .canal(), .aceito_0(), .aceito_2(), .aceito_3(), .sout(), .sout_en());
endmodule
"""
    open(os.path.join(pasta, "gamma_topo8.v"), "w", newline="\n").write(t)
    return par
