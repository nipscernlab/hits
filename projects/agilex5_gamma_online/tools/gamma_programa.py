# -*- coding: utf-8 -*-
"""The C± program of SAPHO for the gamma online filter: the statistics of the gap in stretches of K = 32 samples, the weights in the
float of SAPHO with no divider, one channel or N channels in turn.

    programa(c, canais=1, n_orb=100, K=32) -> the text of the program
        c       the case (case.json): the constants of the pulse (k), QA, QB,
                the filled bit of each BCID (cheio) and the width of the ADC (adc_bits)
        canais  1 the system of one channel; 8 the system of 8 channels (the blocks go round the channels)
        n_orb   orbits of stretches per block (100 in the hardware; 10 in the test of 8 channels, to keep the simulation short)

What the program does, block after block:
  1. capture (captura): ceil(NG / K) requests make one orbit, n_orb of them a block. Each request is toma(0, zera) (zera 1 on the first
     of a block: the circuit starts the sums of the peaks from zero); the circuit answers with the stretch of the gap in a FIFO, read
     with in(0) while in(1) (empty) is 0. Word {fim, hist, inicio, d}: d the sample, inicio the first of a stretch of the gap, hist a
     sample before the stretch (only for the pairs), fim the end of the request. For each new sample: Sd, and the products with the
     M - 1 samples before it in the same stretch, exact: the new sample split into a low half (10 bits, centred) and a high half, times
     each sample kept whole in the ring DV; partial sums TA, TB per lag, added into the sums hi 2^24 + lo every nc samples (nc from
     chunk: no partial sum leaves 32 bits).
  2. the sums of the peaks from the circuit, links 5 to 9: the overflow bit, Sp and Qp (hi, lo).
  3. the weights (calcula, float, #FROUND 1): the covariance of the gap and Var(r) of the peaks from the sums and the constant counts
     of the orbit (contagens_orbita), the two systems M x M (L D L' in place, by rows of the lower triangle), the amplitude and phase
     weights rounded to integers. Every division is a * inv(b): 1/b by Newton (3 iterations from 48/17 - 32/17 m, m = b brought to
     [0,5; 1) by the bits of the exponent), so SAPHO has no float divider. The block keeps the weights on c0 <= 0, Var(r) <= c0, a pivot
     <= 0, a normalising sum <= 0, det = 0 or an overflow bit.
  4. the weights to the circuit: toma(2) (taken at the start of the safe window of the long gap), the 2 M weights by out(0) in two
     bursts, out(0, WQA) and out(0, WQB), a word a clock (amplitude, then phase, oldest tap first); with 8 channels
     out(1, ch) chooses the channel at the start of the block and toma(3) copies the weights to it.
The model of the same arithmetic, operation by operation: tools/gamma_pesos.py (calcula) and tools/sapho_float.py.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

NBC, GAP0, P_SPLIT, WMAX, K_TRECHO = 3564, 25, 10, 131071, 32


# ---------------------------------------------------------------------------------------------------- the orbit and the counts ---

def gap_da_orbita(cheio):
    """the gap bit of each BCID: an empty BC GAP0 or more after the last collision and with no collision in the next BC (around the
    orbit)."""
    ch = [bool(x) for x in cheio]
    assert len(ch) == NBC and any(ch)
    ult, prox = [0] * NBC, [0] * NBC
    d = NBC
    for n in range(2 * NBC):
        d = 0 if ch[n % NBC] else d + 1
        ult[n % NBC] = d
    d = NBC
    for n in reversed(range(2 * NBC)):
        d = 0 if ch[n % NBC] else d + 1
        prox[n % NBC] = d
    return [ult[n] >= GAP0 and prox[n] >= 2 for n in range(NBC)]


def contagens_orbita(cheio, M, orb=100):
    """the counts of a block: orb orbits, each from BCID 0 to NBC - 1, the pairs of each lag only inside the orbit (the stretches of a
    turn see each gap sample of an orbit once as new).
    The circuit and the program pair only samples of the same stretch of the gap (inicio restarts the pairs), while np counts every pair
    with both samples in the gap. The two agree while M - 1 <= GAP0: two stretches of the gap are at least GAP0 + 1 BCs apart (a stretch
    starts GAP0 BCs after a collision)."""
    assert M - 1 <= GAP0, f"M = {M}: the pairs across two stretches of the gap would enter np (M - 1 must be <= {GAP0})"
    gap = gap_da_orbita(cheio)
    n = orb * sum(1 for g in gap if g)
    np_ = [orb * sum(1 for b in range(l_, NBC) if gap[b] and gap[b - l_]) for l_ in range(M)]
    return dict(n=n, np=np_, npk=orb * sum(1 for x in cheio if x))


def chunk(dmax):
    """how many products d l or d h fit in one partial sum before the exact sum, for |d| <= dmax."""
    hmax = (dmax + (1 << (P_SPLIT - 1))) >> P_SPLIT
    n = ((1 << 31) - 1 - (1 << 25)) // (dmax * max(1 << (P_SPLIT - 1), hmax))
    assert n >= 1 and dmax < (1 << 20), "|d| too wide for the product by parts"
    return n


def faixa_rhs(k):
    """the range of samples where the right-hand sides and the normalising vectors are nonzero (the pulse reaches only the last ones)."""
    M = k["M"]
    nz = [i for i in range(M) if any(v[i] for v in (k["GA24"], k["RHS24"][0], k["RHS24"][1], k["GA30"], k["GB30"]))]
    return min(nz), max(nz) + 1


def ind(linhas, n):
    return [("    " * n + x) for x in linhas]


# ------------------------------------------------------------------------------------------------------------- 1. the capture ---

def captura(M, WD, dmax, NG, n_orb, K=K_TRECHO):
    """the lines of one block of stretches (the sums PHH/PLL, sdh/sdl), then the sums of the peaks from the circuit."""
    nc = chunk(dmax)
    half, msk = 1 << (P_SPLIT - 1), (1 << P_SPLIT) - 1
    n_req = n_orb * (-(-NG // K))
    descarrega = [f"for (l = 0; l < {M}; l++)", "{", "    PLL[l] = PLL[l] + TB[l] + ((16383 & TA[l]) << 10);",
                  "    PHH[l] = PHH[l] + (TA[l] >>> 14) + (PLL[l] >>> 24);", "    PLL[l] = 16777215 & PLL[l];", "    TA[l] = 0;", "    TB[l] = 0;",
                  "}", "sdh = sdh + (sdl >>> 24);", "sdl = 16777215 & sdl;"]
    novo = [f"lx = ({msk} & (dx + {half})) - {half};", f"hx = (dx - lx) >>> {P_SPLIT};", "sdl = sdl + dx;",
            "lm = kr;", f"if ({M} < lm) lm = {M};", "q = p;", "for (l = 0; l < lm; l++)", "{",
            "    TB[l] = TB[l] + lx * DV[q];", "    TA[l] = TA[l] + hx * DV[q];", f"    if (q == 0) q = {M};", "    q--;", "}",
            "cn++;", f"if (cn == {nc})", "{"] + ind(descarrega, 1) + ["    cn = 0;", "}"]
    amostra = [f"if (1 & (w >> {WD})) kr = 0;", f"dx = (w << {32 - WD}) >>> {32 - WD};", "DV[p] = dx;", "kr++;",
               f"if ((1 & (w >> {WD + 1})) == 0)", "{"] + ind(novo, 1) + ["}", "p++;", f"if (p == {M}) p = 0;"]
    return (["int ob = 0;", "int w;", "int fim;", "int dx;", "int lx;", "int hx;", "int kr;", "int lm;", "int l;", "int q;",
             "int p = 0;", "int cn = 0;", f"for (l = 0; l < {M}; l++)", "{", "    TA[l] = 0;", "    TB[l] = 0;", "}", "do", "{",
             "    if (ob) toma(0, 0);", "    else toma(0, 1);", "    kr = 0;", "    fim = 0;", "    do", "    {", "        while (in(1)) { }",
             "        w = in(0);", f"        fim = w >> {WD + 2};", "        if (fim == 0)", "        {"] + ind(amostra, 3) +
            ["        }", "    } while (fim == 0);", "    ob++;", f"}} while ({n_req} > ob);"] + descarrega +
            ["int ov = cade(5);", "sph = cade(6);", "spl = cade(7);", "qph = cade(8);", "qpl = cade(9);"])


# ------------------------------------------------------------------------------------- 3. the weights: the helpers and calcula ---

def rotinas(M):
    """inv (1/b with no divider), ldl, resolve, f64 (a sum hi 2^24 + lo as float) and inteiro (round and saturate a weight)."""
    return f"""
// 1/b with no divider: b brought to m in [0,5; 1) by the bits of its exponent (copy), the guess 48/17 - 32/17 m and 3 iterations of
// Newton, x = x (2 - m x); the exponent of the result is put back by its bits, and the sign
float inv(float b)
{{
    int w;
    int e;
    int ex;
    int sg;
    float m;
    float x;
    copy(b, w);
    sg = w >> 31;
    e = 255 & (w >> 23);
    if (127 < e) e = e - 256;
    w = (8388607 & w) | {233 << 23};
    copy(w, m);
    x = {48 / 17!r} - {32 / 17!r} * m;
    x = x * (2.0 - m * x);
    x = x * (2.0 - m * x);
    x = x * (2.0 - m * x);
    copy(x, w);
    ex = 255 & (w >> 23);
    if (127 < ex) ex = ex - 256;
    ex = ex - e - 23;
    w = (8388607 & w) | ((255 & ex) << 23) | (sg << 31);
    copy(w, x);
    return x;
}}

// L D L' in place (L unit lower in LM, by rows), D in DD and its inverse in DI; a pivot <= 0 sets PIV (the block keeps the weights)
void ldl()
{{
    int j;
    int r;
    int q;
    int bj = 0;
    int rb;
    float acc;
    float di;
    for (j = 0; j < NW; j++)
    {{
        acc = LM[bj + j];
        for (q = 0; q < j; q++) acc = acc - LM[bj + q] * LM[bj + q] * DD[q];
        DD[j] = acc;
        if (acc < 0.0)
        {{
            PIV = 1;
            return;
        }}
        if (acc == 0.0)
        {{
            PIV = 1;
            return;
        }}
        di = inv(acc);
        DI[j] = di;
        rb = bj + j + 1;
        for (r = j + 1; r < NW; r++)
        {{
            acc = LM[rb + j];
            for (q = 0; q < j; q++) acc = acc - LM[rb + q] * LM[bj + q] * DD[q];
            LM[rb + j] = acc * di;
            rb = rb + r + 1;
        }}
        bj = bj + j + 1;
    }}
}}

// L D L' ws = rh: forward with L, the division by D (DI), backward with L', all in ws (the backward step reads ws[r] of the forward
// one before writing it, and the ws[kk] after r are already final): no array of its own (it keeps the data memory small)
void resolve()
{{
    int r;
    int q;
    int kk;
    int rb = 0;
    int kb;
    float acc;
    for (r = 0; r < NW; r++)
    {{
        acc = rh[r];
        for (kk = 0; kk < r; kk++) acc = acc - LM[rb + kk] * ws[kk];
        ws[r] = acc;
        rb = rb + r + 1;
    }}
    rb = {M * (M - 1) // 2};
    for (q = 0; q < NW; q++)
    {{
        r = {M - 1} - q;
        acc = ws[r] * DI[r];
        kb = rb + r + 1;
        for (kk = r + 1; kk < NW; kk++)
        {{
            acc = acc - LM[kb + r] * ws[kk];
            kb = kb + kk + 1;
        }}
        ws[r] = acc;
        rb = rb - r;
    }}
}}

// a sum kept as hi 2^24 + lo, as a float
float f64(int h, int l)
{{
    return h * 16777216.0 + l;
}}

// a weight: saturated at +-WMAX, rounded half away from zero (the conversion float -> int of SAPHO truncates)
int inteiro(float x)
{{
    if ({float(WMAX)!r} < x) return {WMAX};
    if (x < -{float(WMAX)!r}) return -{WMAX};
    if (x < 0.0) x = x - 0.5;
    else x = x + 0.5;
    int xi = x;
    return xi;
}}
"""


def calcula(k, QA, QB, cont, lo, hi):
    """the weights of a block from its sums: 1 when WQA and WQB are new, 0 when the weights are kept. To keep the data memory small
    beta cl is kept in rh while the matrix is built (rh is set only after), and the amplitude weights are worked
    out right after their solution, so W3 keeps only the two phase solutions; WQA may then change in a block that keeps the weights,
    which does not matter, as the weights go out only when calcula gives 1."""
    M, K0, R = k["M"], k["K0"], k["R"]
    return f"""
int calcula()
{{
    float cl[NW];
    float W3[{2 * M}];
    int k;
    int r;
    int c;
    int bq;
    int j2;
    int jlo;
    int jhi;
    int fs;
    int so;
    float gm;
    float alpha;
    float beta;
    float tsa;
    float sn;
    float sa;
    PIV = 0;
    float mu = f64(sdh, sdl) * {1.0 / cont["n"]!r};
    float mu2 = mu * mu;
    for (k = 0; k < NW; k++) cl[k] = f64(PHH[k], PLL[k]) * INP[k] - mu2;
    float ip = {1.0 / cont["npk"]!r};
    float mp = f64(sph, spl) * ip;
    float vr = f64(qph, qpl) * ip - mp * mp;
    float c0 = cl[0];
    if (c0 < 0.0) return 0;
    if (c0 == 0.0) return 0;
    if (vr < c0) return 0;
    if (vr == c0) return 0;
    float t = (vr - c0) * inv(c0 * {k['HHP28'] / 2.0 ** 28!r});
    float ic = inv(c0);
    for (k = 0; k < NW; k++) cl[k] = cl[k] * ic;
    for (fs = 0; fs < 2; fs++)
    {{
        if (fs) tsa = t * {k['SA016'] / 2.0 ** 16!r};
        else tsa = t * {k['SA16'] / 2.0 ** 16!r};
        alpha = tsa * inv(1.0 + tsa);
        beta = 1.0 - alpha;
        for (k = 0; k < NW; k++) rh[k] = beta * cl[k];
        bq = 0;
        for (r = 0; r < NW; r++)
        {{
            for (c = 0; c < r + 1; c++)
            {{
                gm = 0.0;
                jlo = r + {K0 - M + 1};
                if (jlo < 0) jlo = 0;
                jhi = c + {K0};
                if (jhi > {R - 1}) jhi = {R - 1};
                if (fs) for (j2 = jlo; j2 < jhi + 1; j2++) gm = gm + U0Q[j2] * (F1Q[r - j2 + {K0}] * F1Q[c - j2 + {K0}] + F2Q[r - j2 + {K0}] * F2Q[c - j2 + {K0}]);
                else for (j2 = jlo; j2 < jhi + 1; j2++) gm = gm + UQ[j2] * (HQ[r - j2 + {K0}] * HQ[c - j2 + {K0}]);
                LM[bq + c] = alpha * gm + rh[r - c];
            }}
            bq = bq + r + 1;
        }}
        ldl();
        if (PIV) return 0;
        for (so = fs; so < fs + fs + 1; so++)
        {{
            for (k = 0; k < NW; k++) rh[k] = 0.0;
            for (k = {lo}; k < {hi}; k++) rh[k] = RHS[{hi - lo} * so + k - {lo}];
            resolve();
            if (so) for (k = 0; k < NW; k++) W3[{M} * (so - 1) + k] = ws[k];
            else
            {{
                sn = 0.0;
                for (k = {lo}; k < {hi}; k++) sn = sn + GA[k - {lo}] * ws[k];
                if (sn < 0.0) return 0;
                if (sn == 0.0) return 0;
                sa = {2.0 ** QA!r} * inv(sn);
                for (k = 0; k < NW; k++) WQA[k] = inteiro(ws[k] * sa);
            }}
        }}
    }}
    float s00 = 0.0;
    float s01 = 0.0;
    float s10 = 0.0;
    float s11 = 0.0;
    for (k = {lo}; k < {hi}; k++)
    {{
        s00 = s00 + GA[k - {lo}] * W3[k];
        s01 = s01 + GB[k - {lo}] * W3[k];
        s10 = s10 + GA[k - {lo}] * W3[{M} + k];
        s11 = s11 + GB[k - {lo}] * W3[{M} + k];
    }}
    float det = s00 * s11 - s01 * s10;
    if (det == 0.0) return 0;
    float sb = {2.0 ** QB!r} * inv(det);
    for (k = 0; k < NW; k++) WQB[k] = inteiro((s00 * W3[{M} + k] - s10 * W3[k]) * sb);
    return 1;
}}
"""


# -------------------------------------------------------------------------------------------------------------- the program ---

def programa(c, canais=1, n_orb=100, K=K_TRECHO):
    k, QA, QB = c["k"], c["QA"], c["QB"]
    M, R = k["M"], k["R"]
    WD = c["adc_bits"] + 5
    dmax = 16 * ((1 << c["adc_bits"]) - 1)
    lo, hi = faixa_rhs(k)
    cont = contagens_orbita(c["cheio"], M, n_orb)
    NG = sum(1 for g in gap_da_orbita(c["cheio"]) if g)
    fa = lambda v, q: "{" + ", ".join(repr(x / 2.0 ** q) for x in v) + "}"  # noqa: E731  a constant of the pulse, Q format to float
    rhs = [x / 2.0 ** 24 for v in (k["GA24"], k["RHS24"][0], k["RHS24"][1]) for x in v[lo:hi]]
    cab = [f"// The gamma online filter on SAPHO, {k['fam']} pulse, the gap in stretches of {K}, {canais} channel(s), M = {M},",
           f"// QA = {QA}, QB = {QB}, {n_orb} orbits per block (written by tools/gamma_programa.py; do not edit by hand)",
           "#NUBITS 32", "#NBMANT 23", "#NBEXPO 8", "#FROUND 1", "#NUIOIN 2", f"#NUIOOU {2 if canais > 1 else 1}", "", f"#define NW {M}", ""]
    const = [f"float HQ[NW] = {fa(k['HQ'], 30)};", f"float F1Q[NW] = {fa(k['F1Q'], 30)};", f"float F2Q[NW] = {fa(k['F2Q'], 30)};",
             f"float UQ[{R}] = {fa(k['UQ'], k['SU'])};", f"float U0Q[{R}] = {fa(k['U0Q'], k['SU0'])};",
             f"float RHS[{3 * (hi - lo)}] = {{{', '.join(repr(x) for x in rhs)}}};",
             f"float GA[{hi - lo}] = {fa(k['GA30'][lo:hi], 30)};", f"float GB[{hi - lo}] = {fa(k['GB30'][lo:hi], 30)};",
             f"float INP[NW] = {{{', '.join(repr(1.0 / x) for x in cont['np'])}}};"]
    var = [f"float LM[{M * (M + 1) // 2}];", "float DD[NW];", "float DI[NW];", "float rh[NW];", "float ws[NW];", "int WQA[NW];",
           "int WQB[NW];", "int PIV;", "int PHH[NW];", "int PLL[NW];", "int sdh;", "int sdl;", "int sph;", "int spl;", "int qph;",
           "int qpl;", f"int DV[{M}];", f"int TA[{M}];", f"int TB[{M}];"]
    zera = ["sdh = 0;", "sdl = 0;", "sph = 0;", "spl = 0;", "qph = 0;", "qpl = 0;", "for (k = 0; k < NW; k++)", "{", "    PHH[k] = 0;",
            "    PLL[k] = 0;", "}"]
    pesos = ["if (ov) ok = 0;", "else ok = calcula();", "if (ok)", "{", "    toma(2, 1);"] + \
        ["    out(0, WQA);", "    out(0, WQB);"] + \
        (["    toma(3, 1);"] if canais > 1 else []) + ["}"]
    corpo = zera + captura(M, WD, dmax, NG, n_orb, K) + pesos
    if canais > 1:
        assert canais & (canais - 1) == 0
        corpo = ["out(1, ch);"] + corpo + [f"ch = {canais - 1} & (ch + 1);"]
    main = ["void main()", "{", "    int k;", "    int ok;"] + (["    int ch = 0;"] if canais > 1 else []) + \
        ["    while (1)", "    {"] + ind(corpo, 2) + ["    }", "}"]
    return "\n".join(cab + const + var) + "\n" + rotinas(M) + calcula(k, QA, QB, cont, lo, hi) + "\n" + "\n".join(main) + "\n"
