# -*- coding: utf-8 -*-
"""The check of the gamma online filter: the Verilog, simulated, against its model, bit for bit, on a synthetic input. sim/run.sh runs
the whole check; this file has its steps.

  seq <case.json> <seq.bin> [orbits] [seed]
      A synthetic sequence for the pulse of the case: pile-up on the filled BCs of the orbit (case.json, cheio), with the wave of the
      region taken from rtl/components/shaper/lar/waves/<nome>.csv, Gaussian noise and a pedestal, as unsigned 16-bit little-endian
      samples, one per BC, the first at BCID 0 (default 300 orbits, seed 1). The testbench repeats it around when it ends.
  gera <case.json> <seq.bin> <dir> <canais> <n_orb>
      Writes in <dir> the C± program (gamma_sapho.cmm for 1 channel, gamma_sapho8.cmm for 8; n_orb orbits of stretches per block, 100
      in the hardware), the top (tools/gamma_hdl.py), case.json with the start of the mean per class (the mean of each class over the
      sequence, as in the simulation the memory of the means starts from it) and, for 8 channels, canais.txt (channel c reads the
      sequence from c/8 of it on). The program is then compiled with the yanc in <dir> (sim/build.sh).
  confere <dir> <seq.bin> <base> [offset] [window]
      Rebuilds in the model what the circuit did, with the instants the testbench wrote (<base>.bin, <base>.txt, tb_gamma.cpp), and
      compares bit for bit, in pieces of 200 orbits:
        d of every sample (the moving average per class);
        the weights of each exchange: the sums of the block rebuilt stretch by stretch, with the d of the orbit of each request, and
          gamma_pesos.calcula on them (the arithmetic of the program, in the float of SAPHO);
        the two outputs of every sample, with the weights of each exchange from its T to the next, zero before the first and off the
          filled BCs; and the writing of the weights inside the window (no filled BC between the T and the last weight).
      offset: the sample of the sequence at which the channel starts (8 channels); window: BCs around the copy that must be empty.
      Exit status 0 when everything is equal and there was at least one exchange of weights.
  confere8 <dir> <seq.bin> <base>
      Each of the 8 channels of tb_gamma8.cpp (<base>_c<c>.bin, .txt) checked as one channel, with its offset and a window of 5 BCs.
"""
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
WAVES = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(HERE))), "rtl", "components", "shaper", "lar", "waves")

NBC, FRAC, KSH = 3564, 20, 16
PIECE = 200 * NBC


# ------------------------------------------------------------------------------------------------------------- the input ---

def seq(case, out, orbits=300, seed=1, mu=20.0, p_hit=0.05, amp=30.0, sigma=8.7, ped=1000):
    """the synthetic sequence: on each filled BC, Poisson(mu) interactions, each depositing with probability p_hit an amplitude
    exponential of mean amp (ADC counts at the peak); the pulse is the wave of the region sampled every 25 ns with its peak in the BC
    of the deposit (two samples before it, the rest after); then the noise and the pedestal, rounded and limited to the ADC."""
    c = json.load(open(case))
    orbits, seed = int(orbits), int(seed)
    t, a = np.loadtxt(os.path.join(WAVES, c["nome"] + ".csv"), delimiter=",", skiprows=1, unpack=True)
    j = np.arange(-2, int((t[-1]) // 25) + 1)
    h = np.interp(25.0 * j, t, a, left=0.0, right=0.0)
    rng = np.random.default_rng(seed)
    n = orbits * NBC
    cheio = np.tile(np.array(c["cheio"], bool), orbits)
    dep = np.zeros(n)
    nh = rng.binomial(rng.poisson(mu, n), p_hit) * cheio
    for q in range(1, int(nh.max()) + 1):
        sel = nh >= q
        dep[sel] += rng.exponential(amp, int(sel.sum()))
    r = np.convolve(dep, h)[2:2 + n]                  # h[0] is two samples before the peak
    r += ped + rng.normal(0.0, sigma, n)
    x = np.clip(np.rint(r), 0, (1 << c["adc_bits"]) - 1).astype("<u2")
    x.tofile(out)
    print("seq: %d orbits, mean %.1f, max %d" % (orbits, x.mean(), x.max()))


def media0(x, cl):
    """the mean of each class over the sequence, with FRAC fraction bits: the start of the memory of the means."""
    c = cl[np.arange(len(x)) % NBC]
    s = np.bincount(c, weights=x.astype(np.float64), minlength=64)
    m = np.bincount(c, minlength=64)
    return np.rint(s / np.maximum(m, 1) * 2.0 ** FRAC).astype(np.int64)


# ------------------------------------------------------------------------------------------------------------- the files ---

def gera(case, seqf, pasta, canais, n_orb):
    import gamma_hdl as GH
    import gamma_programa as GPR
    canais, n_orb = int(canais), int(n_orb)
    c = json.load(open(case))
    x = np.fromfile(seqf, "<u2").astype(np.int64)
    assert len(x) % NBC == 0
    c["media0"] = [int(v) for v in media0(x, np.array(c["classe"], np.int64))]
    os.makedirs(pasta, exist_ok=True)
    nome = "gamma_sapho" if canais == 1 else "gamma_sapho8"
    open(os.path.join(pasta, nome + ".cmm"), "w", newline="\n").write(GPR.programa(c, canais=canais, n_orb=n_orb))
    if canais == 1:
        GH.escreve(pasta, c, c["larguras"], 0, nome, n_orb=n_orb)
    else:
        GH.escreve8(pasta, c, [c["media0"]] * canais, 0, nome, canais, n_orb=n_orb, larguras=c["larguras"])
        with open(os.path.join(pasta, "canais.txt"), "w", newline="\n") as f:
            for k in range(canais):
                f.write("%s %d\n" % (os.path.basename(seqf), k * len(x) // canais))
    json.dump(c, open(os.path.join(pasta, "case.json"), "w", newline="\n"), separators=(",", ":"))


# ------------------------------------------------------------------------------------------------------------- the model ---

def corre(x, cl, m):
    """the moving average per class over x (samples in order, the first at BCID 0); m: the state per class (changed). Gives the mean
    before each sample, rounded to 1/16 ADC, as gamma_avrg_cl subtracts it. Plain Python on lists: about 0.3 s per million samples."""
    xs, cls, st = x.tolist(), cl.tolist(), m.tolist()
    nbc, r5, s4, h = len(cls), 1 << (FRAC - 5), FRAC - 4, 1 << (KSH - 1)
    base16 = [0] * len(xs)
    for t, xv in enumerate(xs):
        c = cls[t % nbc]
        mm = st[c]
        base16[t] = (mm + r5) >> s4
        st[c] = mm + ((((xv << FRAC) - mm) + h) >> KSH)
    m[:] = st
    return np.array(base16, np.int64)


def somas_dos_trechos(d, cap, cheio, M, K, n_orb, Nn):
    """the sums of each block as the circuit and the program form them. Request r (the r-th C) takes the orbit that starts at the
    first BCID 0 after the C, and in it the gap samples of index js to js + K - 1 (js = K (r mod C), C requests a turn) as new: Sd sums
    each new one, P_l each pair (new, l BCs before) with both of the gap in the same orbit; Sp and Qp, the peaks of the whole orbit of
    the request with js = 0. One block: n_orb turns. Gives the list of blocks (ini, fim, st)."""
    import gamma_programa as GPR
    cheio = np.array(cheio, bool)
    gapb = np.array(GPR.gap_da_orbita(cheio), bool)
    cont = GPR.contagens_orbita(cheio, M, n_orb)
    gpos = np.flatnonzero(gapb)
    C = -(-len(gpos) // K)
    nb = n_orb * C
    ini_o = (cap // NBC + 1) * NBC
    ini_o = ini_o[ini_o + NBC <= Nn]
    blocos = []
    for q in range(len(ini_o) // nb):
        st = dict(Sd=0, P=[0] * M, Sp=0, Qp=0, **cont)
        for r_, s0 in enumerate(ini_o[q * nb:(q + 1) * nb]):
            dd = d[s0:s0 + NBC].astype(np.int64)
            js = K * (r_ % C)
            tn = gpos[js:js + K]
            st["Sd"] += int(dd[tn].sum())
            for l_ in range(M):
                t2 = tn[tn - l_ >= 0]
                t2 = t2[gapb[t2 - l_]]
                st["P"][l_] += int((dd[t2] * dd[t2 - l_]).sum())
            if js == 0:
                st["Sp"] += int(dd[cheio].sum())
                st["Qp"] += int((dd[cheio] ** 2).sum())
        blocos.append(dict(fim=int(ini_o[(q + 1) * nb - 1] + NBC - 1), ini=int(ini_o[q * nb]), st=st))
    return blocos


def confere(pasta, seqf, base, desloc=0, janela=0):
    import gamma_pesos as PF
    DES, JAN = int(desloc), int(janela)
    c = json.load(open(os.path.join(pasta, "case.json")))
    par = json.load(open(os.path.join(pasta, "gamma_par.json")))
    M, QA, QB, delta = par["M"], par["QA"], par["QB"], par["delta"]
    cheio, cl = np.array(c["cheio"], bool), np.array(c["classe"], np.int64)
    log = np.fromfile(base + ".bin", "<i4").reshape(-1, 3)
    Nn = len(log)
    sq = np.fromfile(seqf, "<u2").astype(np.int64)
    Ls = len(sq)

    # d, in pieces of whole orbits (the state of the mean goes from one piece to the next)
    d = np.zeros(Nn, np.int64)
    m = np.array(c["media0"], np.int64)
    ok_d = True
    for a in range(0, Nn, PIECE):
        b = min(Nn, a + PIECE)
        x = sq[(np.arange(a, b) + DES) % Ls]
        dd = 16 * x - corre(x, cl, m)
        d[a:b] = dd
        ok_d = ok_d and bool(np.array_equal(dd, log[a:b, 0]))

    def dpega(idx):
        idx = np.asarray(idx, np.int64)
        return np.where(idx >= 0, d[np.maximum(idx, 0)], 0)

    # the events of the testbench: C (request taken), T (exchange: the first BC with the new weights) and W (the 2 M weights)
    ev = [ln.split() for ln in open(base + ".txt") if ln.strip()]
    cap = np.array([int(e[1]) for e in ev if e[0] == "C"], np.int64)
    trocas, at = [], None
    for e in ev:
        if e[0] == "T":
            at = dict(n=int(e[1]), w=[], nw=[])
            trocas.append(at)
        elif e[0] == "W" and at is not None:
            at["w"].append(int(e[2]))
            at["nw"].append(int(e[1]))
    trocas = [t for t in trocas if len(t["w"]) == 2 * M]

    # the weights expected of each block
    blocos = somas_dos_trechos(d, cap, c["cheio"], M, par["K"], par["N_ORB"], Nn)
    esperado = []
    for b in blocos:
        w = PF.calcula(c["k"], QA, QB, b["st"])
        if w is not None:
            esperado.append(w[0] + w[1])
    usados = esperado[:len(trocas)]
    ok_w = len(usados) == len(trocas) and all(t["w"] == e for t, e in zip(trocas, usados)) and len(trocas) > 0
    cdf = lambda n: cheio[(np.asarray(n) - delta) % NBC]  # noqa: E731  the BC the output estimates is filled
    janela_ok = all(not cdf(np.arange(t["n"] + 1, max(t["nw"]) + 2)).any() and
                    (not JAN or not cdf(np.arange(t["n"] - JAN, t["n"] + JAN + 1)).any()) for t in trocas)

    # the outputs: the weights of each exchange hold from its T to the next T, zero before the first
    lim = [0] + [t["n"] for t in trocas] + [Nn]
    ok_ya = ok_yb = True
    for a in range(0, Nn, PIECE):
        b = min(Nn, a + PIECE)
        n_all = np.arange(a, b)
        D = np.stack([dpega(n_all - q) for q in range(M)], 1)              # column q: d of q BCs before
        ya = np.zeros(b - a, np.int64)
        yb = np.zeros(b - a, np.int64)
        for j in range(1, len(lim) - 1):
            s0, s1 = max(a, lim[j]), min(b, lim[j + 1])
            if s0 >= s1:
                continue
            sl = slice(s0 - a, s1 - a)
            wa = np.array(trocas[j - 1]["w"][:M], np.int64)[::-1]
            wb = np.array(trocas[j - 1]["w"][M:], np.int64)[::-1]
            ya[sl] = (D[sl] @ wa + (1 << (QA - 1))) >> QA
            yb[sl] = (D[sl] @ wb + (1 << (QB - 1))) >> QB
        cd = cdf(n_all)
        ya[~cd] = 0
        yb[~cd] = 0
        ok_ya = ok_ya and bool(np.array_equal(ya, log[a:b, 1]))
        ok_yb = ok_yb and bool(np.array_equal(yb, log[a:b, 2]))
    tudo = ok_d and ok_w and ok_ya and ok_yb and janela_ok
    res = dict(M=M, amostras=int(Nn), orbitas=Nn / NBC, pedidos=int(len(cap)), blocos=len(blocos), trocas=len(trocas),
               d_igual=ok_d, pesos_iguais=bool(ok_w), ya_igual=ok_ya, yb_igual=ok_yb, janela_ok=bool(janela_ok),
               escrita_bcs=[int(max(t["nw"]) - t["n"]) for t in trocas], gap_longo=par["gap_longo"])
    json.dump(res, open(base + "_check.json", "w", newline="\n"), indent=1)
    print("%s: M %d, %.0f orbits, %d requests, %d exchanges; d %s, weights %s, ya %s, yb %s, window %s: %s" % (
        os.path.basename(base), M, Nn / NBC, len(cap), len(trocas), ok_d, ok_w, ok_ya, ok_yb, janela_ok,
        "EQUAL" if tudo else "DIFFERENT"), flush=True)
    return 0 if tudo else 1


def confere8(pasta, seqf, base):
    linhas = [ln.split() for ln in open(os.path.join(pasta, "canais.txt")) if ln.strip()]
    falhas = 0
    for k, (_, des) in enumerate(linhas):
        falhas += confere(pasta, seqf, "%s_c%d" % (base, k), des, 5)
    return 1 if falhas else 0


if __name__ == "__main__":
    cmd, arg = sys.argv[1], sys.argv[2:]
    if cmd == "seq":
        seq(*arg)
    elif cmd == "gera":
        gera(*arg)
    elif cmd == "confere":
        sys.exit(confere(*arg))
    elif cmd == "confere8":
        sys.exit(confere8(*arg))
    else:
        sys.exit(__doc__)
