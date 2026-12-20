"""The floating point of SAPHO in Python, bit for bit.

A port of the reference functions of the ALU in the ISS of the yanc (Scripts/iss/sapho_iss.c: pack, ref_fadd, ref_fmlt, ref_fdiv,
ref_i2f, ref_f2i, the comparisons) and of the encoder of the constants of the compiler (Compilers/common/yanc_num.c, yn_encode), for the
format of the program: a 32-bit word, 1 sign bit, 8 bits of exponent in two's complement, 23 bits of mantissa with no hidden bit,
#FROUND 1 (truncates, saturates, and gives zero below the smallest normal).

A word is m * 2^e (m the 23-bit mantissa, normalised with bit 22 at 1, and the signed exponent); the canonical zero is m = 0,
e = -128, sign 0. The functions take and give words (int from 0 to 2^32 - 1).
"""
from fractions import Fraction

NU, MAN, EXP, FROUND = 32, 23, 8, 1
EMIN, EMAX = -(1 << (EXP - 1)), (1 << (EXP - 1)) - 1
MMASK, EMASK, MASK = (1 << MAN) - 1, (1 << EXP) - 1, (1 << NU) - 1
ZERO = 1 << (MAN + EXP - 1)


def sgn(w):
    return (w >> (MAN + EXP)) & 1


def expo(w):
    e = (w >> MAN) & EMASK
    return e - (1 << EXP) if e & (1 << (EXP - 1)) else e


def man(w):
    return w & MMASK


def word(s, e, m):
    return (s << (MAN + EXP)) | ((e & EMASK) << MAN) | (m & MMASK)


def pack(mode, s, M, E):
    """M * 2^E encoded (M an integer >= 0); mode 2 rounds to the nearest (ties to even), 1 truncates; both saturate and flush to zero."""
    if M == 0:
        return ZERO
    p = M.bit_length() - 1
    k = p - (MAN - 1)
    if k > 0:
        q = M >> k
        rem = M & ((1 << k) - 1)
        half = 1 << (k - 1)
        if mode == 2 and (rem > half or (rem == half and (q & 1))):
            q += 1
        ee = E + k
        if (q >> MAN) & 1:
            q >>= 1
            ee += 1
    else:
        q = M << (-k)
        ee = E + k
    if mode == 0:
        return word(s, ee, q)
    if ee > EMAX:
        return word(s, EMAX, MMASK)
    if ee < EMIN:
        return ZERO
    return word(s, ee, q)


def neg(w):
    return w ^ (1 << (MAN + EXP))


def fadd(x, y):
    """x + y, aligned as ula_denorm does (levels 0 and 1)."""
    ex, ey, sx, sy = expo(x), expo(y), sgn(x), sgn(y)
    if ex < ey:
        eb, sh, sb, ss, mb, ms = ey, ey - ex, sy, sx, man(y), man(x)
    else:
        eb, sh, sb, ss, mb, ms = ex, ex - ey, sx, sy, man(x), man(y)
    al = 0 if sh >= MAN else ms >> sh
    if sb == ss:
        T, sr = mb + al, sb
    elif mb >= al:
        T, sr = mb - al, sb
    else:
        T, sr = al - mb, ss
    return pack(1, sr, T, eb)


def fsub(x, y):
    """x - y."""
    return fadd(x, neg(y))


def fmul(x, y):
    return pack(FROUND, sgn(x) ^ sgn(y), man(x) * man(y), expo(x) + expo(y))


def fdiv(x, y):
    """x / y."""
    sq = sgn(x) ^ sgn(y)
    if man(y) == 0:
        return word(sq, EMAX, MMASK)
    A = man(x) << (2 * MAN + 8)
    Q, R = divmod(A, man(y))
    Q = (Q << 1) | (R != 0)
    return pack(FROUND, sq, Q, expo(x) - expo(y) - (2 * MAN + 8) - 1)


def sx32(w):
    w &= MASK
    return w - (1 << NU) if w >> (NU - 1) else w


def i2f(v):
    """signed integer -> float."""
    v = sx32(v)
    return pack(FROUND, int(v < 0), abs(v), 0)


def f2i(w):
    """float -> signed integer, truncating toward zero and saturating."""
    e, s, m = expo(w), sgn(w), man(w)
    big = False
    if e >= 0:
        if m and (m.bit_length() - 1) + e >= NU - 1:
            big = True
        mag = 0 if e >= 64 - MAN else (m << e) & ((1 << 64) - 1)
    else:
        mag = 0 if -e >= 64 else m >> (-e)
        if mag >> (NU - 1):
            big = True
    if big:
        return -(1 << (NU - 1)) if s else (1 << (NU - 1)) - 1
    return -mag if s else mag


def valor(w):
    """the exact value (Fraction)."""
    v = Fraction(man(w)) * Fraction(2) ** expo(w)
    return -v if sgn(w) else v


def menor(x, y):
    """x < y (F_LES compares the values)."""
    return valor(x) < valor(y)


def igual(x, y):
    """x == y as the program compares floats: the values."""
    return valor(x) == valor(y)


def const(texto):
    """the encoder of the constants of the compiler (yn_encode): exact, to the nearest with ties to even, zero below the normal."""
    v = Fraction(str(texto))
    if v == 0:
        return ZERO
    s = int(v < 0)
    v = abs(v)
    lo, hi = 1 << (MAN - 1), 1 << MAN
    k = MAN - (v.numerator.bit_length() - v.denominator.bit_length())
    while True:
        q = (v * Fraction(2) ** k)
        qi = q.numerator // q.denominator
        if qi >= hi:
            k -= 1
        elif qi < lo:
            k += 1
        else:
            break
    e = -k
    if e < EMIN:
        k = -EMIN
        e = EMIN
    q = v * Fraction(2) ** k
    qi, fr = q.numerator // q.denominator, q - q.numerator // q.denominator
    if fr > Fraction(1, 2) or (fr == Fraction(1, 2) and (qi & 1)):
        qi += 1
    if qi == hi:
        qi >>= 1
        e += 1
    if e > EMAX:
        raise OverflowError(texto)
    if qi == 0 or qi < lo:
        return ZERO
    return word(s, e, qi)
