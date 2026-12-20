"""The arithmetic of the weights of the program in the float of SAPHO (tools/gamma_programa.py, the function calcula), operation by
operation, with the arithmetic of SAPHO bit for bit (sapho_float.py). It gives the weights the program writes, so the simulation of the
circuit can be checked against it.

The constants enter as the compiler encodes them: the decimal text the generator writes (repr of the double), rounded to the nearest.
The order of the operations is the one of C±: left to right, parentheses first; the sum and the product of SAPHO are commutative (the
side of each operand does not change the result), only the association matters.

The layout of the vectors is not the one of the program (the program solves in its own ws, keeps beta cl in rh and works out the
amplitude weights right after their solution, to fit the data memory; here ys, W3 of 3 M and the check of sn after the three
solutions): each value comes from the same sequence of operations, so the weights are the same bit for bit (the simulation checks it).

calcula(k, QA, QB, st) -> (wa, wb) lists of integers, or None when the program keeps the weights.
st: the integer sums of the block (Sd, P[M], Sp, Qp) and the counts (n, np[M], npk).
"""
import sapho_float as F

WMAX = 131071
C = F.const
UM, ZERO = C("1.0"), F.ZERO


def faixa_rhs(k):
    M = k["M"]
    nz = [i for i in range(M) if any(v[i] for v in (k["GA24"], k["RHS24"][0], k["RHS24"][1], k["GA30"], k["GB30"]))]
    return min(nz), max(nz) + 1


def cq(v, q):
    return [C(repr(x / 2.0 ** q)) for x in v]


def f64(v):
    h, l = int(v) >> 24, int(v) & (2 ** 24 - 1)
    return F.fadd(F.fmul(F.i2f(h), C("16777216.0")), F.i2f(l))


def inteiro(x):
    if F.menor(C(repr(float(WMAX))), x):
        return WMAX
    if F.menor(x, C("-" + repr(float(WMAX)))):
        return -WMAX
    x = F.fsub(x, C("0.5")) if F.menor(x, ZERO) else F.fadd(x, C("0.5"))
    return F.f2i(x)


K1, K2, DOIS = C(repr(48 / 17)), C(repr(32 / 17)), C("2.0")


def inv(b):
    """1/b as the program does it, with no divider: b brought to m in [0.5, 1) by the bits of the exponent, first guess
    48/17 - 32/17 m, 3 Newton iterations x = x (2 - m x), the exponent of the result corrected by those bits and the sign put back."""
    w = b
    sg = w >> 31
    e = 255 & (w >> 23)
    if 127 < e:
        e -= 256
    m = (8388607 & w) | (233 << 23)
    x = F.fsub(K1, F.fmul(K2, m))
    for _ in range(3):
        x = F.fmul(x, F.fsub(DOIS, F.fmul(m, x)))
    w = x
    ex = 255 & (w >> 23)
    if 127 < ex:
        ex -= 256
    ex = ex - e - 23
    return ((8388607 & w) | ((255 & ex) << 23) | (sg << 31)) & F.MASK


def ldl(LM, M):
    DD, DI = [0] * M, [0] * M
    bj = 0
    for j in range(M):
        acc = LM[bj + j]
        for q in range(j):
            acc = F.fsub(acc, F.fmul(F.fmul(LM[bj + q], LM[bj + q]), DD[q]))
        DD[j] = acc
        if F.menor(acc, ZERO) or F.igual(acc, ZERO):
            return None
        di = inv(acc)
        DI[j] = di
        rb = bj + j + 1
        for r in range(j + 1, M):
            acc = LM[rb + j]
            for q in range(j):
                acc = F.fsub(acc, F.fmul(F.fmul(LM[rb + q], LM[bj + q]), DD[q]))
            LM[rb + j] = F.fmul(acc, di)
            rb = rb + r + 1
        bj = bj + j + 1
    return DD, DI


def resolve(LM, DI, rh, ws, M):
    ys = [0] * M
    rb = 0
    for r in range(M):
        acc = rh[r]
        for kk in range(r):
            acc = F.fsub(acc, F.fmul(LM[rb + kk], ys[kk]))
        ys[r] = acc
        rb = rb + r + 1
    rb = M * (M - 1) // 2
    for q in range(M):
        r = M - 1 - q
        acc = F.fmul(ys[r], DI[r])
        kb = rb + r + 1
        for kk in range(r + 1, M):
            acc = F.fsub(acc, F.fmul(LM[kb + r], ws[kk]))
            kb = kb + kk + 1
        ws[r] = acc
        rb = rb - r


def calcula(k, QA, QB, st):
    M, K0, R = k["M"], k["K0"], k["R"]
    lo, hi = faixa_rhs(k)
    HQ, F1Q, F2Q = cq(k["HQ"], 30), cq(k["F1Q"], 30), cq(k["F2Q"], 30)
    UQ, U0Q = cq(k["UQ"], k["SU"]), cq(k["U0Q"], k["SU0"])
    RHS = [C(repr(x / 2.0 ** 24)) for v in (k["GA24"], k["RHS24"][0], k["RHS24"][1]) for x in v[lo:hi]]
    GA, GB = cq(k["GA30"][lo:hi], 30), cq(k["GB30"][lo:hi], 30)
    INP = [C(repr(1.0 / x)) for x in st["np"]]          # the counts are constants of the program (contagens_orbita)
    mu = F.fmul(f64(st["Sd"]), C(repr(1.0 / st["n"])))
    mu2 = F.fmul(mu, mu)
    cl = [F.fsub(F.fmul(f64(st["P"][j]), INP[j]), mu2) for j in range(M)]
    ip = C(repr(1.0 / st["npk"]))
    mp = F.fmul(f64(st["Sp"]), ip)
    vr = F.fsub(F.fmul(f64(st["Qp"]), ip), F.fmul(mp, mp))
    c0 = cl[0]
    if F.menor(c0, ZERO) or F.igual(c0, ZERO) or F.menor(vr, c0) or F.igual(vr, c0):
        return None
    t = F.fmul(F.fsub(vr, c0), inv(F.fmul(c0, C(repr(k["HHP28"] / 2.0 ** 28)))))
    ic = inv(c0)
    cl = [F.fmul(x, ic) for x in cl]
    W3 = [0] * (3 * M)
    ws = [0] * M
    LM = [0] * (M * (M + 1) // 2)
    for fs in range(2):
        tsa = F.fmul(t, C(repr((k["SA016"] if fs else k["SA16"]) / 2.0 ** 16)))
        alpha = F.fmul(tsa, inv(F.fadd(UM, tsa)))
        beta = F.fsub(UM, alpha)
        br = [F.fmul(beta, x) for x in cl]
        bq = 0
        for r in range(M):
            for c in range(r + 1):
                gm = ZERO
                jlo = max(0, r + K0 - M + 1)
                jhi = min(R - 1, c + K0)
                for j2 in range(jlo, jhi + 1):
                    a, b = r - j2 + K0, c - j2 + K0
                    if fs:
                        p = F.fadd(F.fmul(F1Q[a], F1Q[b]), F.fmul(F2Q[a], F2Q[b]))
                        gm = F.fadd(gm, F.fmul(U0Q[j2], p))
                    else:
                        gm = F.fadd(gm, F.fmul(UQ[j2], F.fmul(HQ[a], HQ[b])))
                LM[bq + c] = F.fadd(F.fmul(alpha, gm), br[r - c])
            bq = bq + r + 1
        r_ = ldl(LM, M)
        if r_ is None:
            return None
        DD, DI = r_
        for so in range(fs, 2 * fs + 1):
            rh = [ZERO] * M
            for j in range(lo, hi):
                rh[j] = RHS[(hi - lo) * so + j - lo]
            resolve(LM, DI, rh, ws, M)
            W3[M * so:M * so + M] = ws
    sn = ZERO
    for j in range(lo, hi):
        sn = F.fadd(sn, F.fmul(GA[j - lo], W3[j]))
    if F.menor(sn, ZERO) or F.igual(sn, ZERO):
        return None
    sa = F.fmul(C(repr(2.0 ** QA)), inv(sn))
    wa = [inteiro(F.fmul(W3[j], sa)) for j in range(M)]
    s00 = s01 = s10 = s11 = ZERO
    for j in range(lo, hi):
        s00 = F.fadd(s00, F.fmul(GA[j - lo], W3[M + j]))
        s01 = F.fadd(s01, F.fmul(GB[j - lo], W3[M + j]))
        s10 = F.fadd(s10, F.fmul(GA[j - lo], W3[2 * M + j]))
        s11 = F.fadd(s11, F.fmul(GB[j - lo], W3[2 * M + j]))
    det = F.fsub(F.fmul(s00, s11), F.fmul(s01, s10))
    if F.igual(det, ZERO):
        return None
    sb = F.fmul(C(repr(2.0 ** QB)), inv(det))
    wb = [inteiro(F.fmul(F.fsub(F.fmul(s00, W3[2 * M + j]), F.fmul(s10, W3[M + j])), sb)) for j in range(M)]
    return wa, wb
