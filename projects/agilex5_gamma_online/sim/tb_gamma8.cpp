// The testbench of the 8-channel system under Verilator (gamma_sistema8: the circuit and the SAPHO processor, two
// clocks). One sample a cycle, channel 0 to 7 in turn; channel c reads its sequence (unsigned 16-bit little-endian, one per BC, repeated
// around) from sample <offset c> on. For each channel c it writes, in the format of tb_gamma.cpp, so that gamma_test.py confere checks
// each channel as one channel:
//   <out>_c<c>.bin   per BC of the channel, three 32-bit integers: d (1/16 ADC), the amplitude and the phase outputs;
//   <out>_c<c>.txt   C n    a request for a stretch of the channel taken: n the BC (index in the channel) of the last d of the
//                             channel before the first one the circuit sees after taking it (the stretch starts at the next BCID 0);
//                      T n    the copy of the weights to the channel, n the first BC of the channel whose d reaches the filters after it,
//                      W n v  the 2 M words of the queue at the copy (as tb_gamma writes them, first written first).
// and <out>_eventos.txt, every event with the cycle: C t c, P t (toma(2) taken), K t c (copy), W t v, S t v (out(1)).
// Usage: Vgamma_sistema8 <canais.txt> <out> <period of SAPHO, ps> <copies> <orbits after> <max cycles> <WD> <WYA> <WYB> <2 M> <LAT_D>
// Waveform: built with -CFLAGS -DGAMMA_WAVE, --trace and +define+YANC_TRACE (the variables, the C± line and the
// opcode of SAPHO, as in the waveform of the yanc and of AURORA), it writes <out>.vcd (text VCD) between the cycles in GAMMA_WAVE_FROM and
// GAMMA_WAVE_TO (environment; clk cycles of 320 MHz); gen_gtkw of the yanc formats it with the translate files of the program.
//   canais.txt: 8 lines "<seq.bin> <offset>". It stops <orbits after> orbits after every channel has had <copies> copies, or after
//   <max cycles>.
#include <cstdint>  // long long throughout: the times in ps pass 2^31 (long is 32 bits on Windows)
#include <cstdio>
#include <cstdlib>
#include <algorithm>
#include <map>
#include <string>
#include <vector>
#include "Vgamma_sistema8.h"
#include "verilated.h"
#ifdef GAMMA_WAVE
#include "verilated_vcd_c.h"
#endif

double sc_time_stamp() { return 0; }  // the legacy time hook some builds of Verilator still link to

static int32_t sx(uint32_t v, int bits) { return (int32_t)(v << (32 - bits)) >> (32 - bits); }

int main(int argc, char **argv) {
    Verilated::commandArgs(argc, argv);
    if (argc < 12) { fprintf(stderr, "usage: %s canais.txt out period_ps copies orbits max_cycles WD WYA WYB 2M LAT_D\n", argv[0]); return 2; }
    const int NC = 8, NBC = 3564;
    std::map<std::string, std::vector<uint16_t>> arqs;
    std::vector<const std::vector<uint16_t> *> seq(NC);
    std::vector<long long> off(NC);
    {
        FILE *fl = fopen(argv[1], "r");
        if (!fl) { perror(argv[1]); return 2; }
        char nome[4096];
        for (int c = 0; c < NC; c++) {
            if (fscanf(fl, "%4095s %lld", nome, &off[c]) != 2) { fprintf(stderr, "canais.txt: line %d\n", c); return 2; }
            if (!arqs.count(nome)) {
                FILE *fs = fopen(nome, "rb");
                if (!fs) { perror(nome); return 2; }
                std::vector<uint16_t> v;
                uint16_t b[65536]; size_t r;
                while ((r = fread(b, 2, 65536, fs)) > 0) v.insert(v.end(), b, b + r);
                fclose(fs);
                arqs[nome] = v;
            }
            seq[c] = &arqs[nome];
        }
        fclose(fl);
    }
    std::string base = argv[2];
    const long long TS = atoll(argv[3]), COPIAS = atoll(argv[4]), ORBS = atoll(argv[5]), MAXC = atoll(argv[6]);
    const int WD = atoi(argv[7]), WYA = atoi(argv[8]), WYB = atoi(argv[9]), DOISM = atoi(argv[10]), LATD = atoi(argv[11]);
    const long long TC = 3125;                       // the clock of the samples, 320 MHz
    FILE *fb[NC], *ft[NC];
    for (int c = 0; c < NC; c++) {
        fb[c] = fopen((base + "_c" + std::to_string(c) + ".bin").c_str(), "wb");
        ft[c] = fopen((base + "_c" + std::to_string(c) + ".txt").c_str(), "w");
    }
    FILE *fe = fopen((base + "_eventos.txt").c_str(), "w");
    std::vector<int32_t> dq[NC], yq[NC], buf[NC];
    std::vector<int32_t> fila;                  // the words written by out(0), in order
    Vgamma_sistema8 *top = new Vgamma_sistema8;
#ifdef GAMMA_WAVE
    Verilated::traceEverOn(true);
    VerilatedVcdC *onda = new VerilatedVcdC;
    top->trace(onda, 99);
    onda->open((base + ".vcd").c_str());
    const long long ODE = getenv("GAMMA_WAVE_FROM") ? atoll(getenv("GAMMA_WAVE_FROM")) : 0;
    const long long OATE = getenv("GAMMA_WAVE_TO") ? atoll(getenv("GAMMA_WAVE_TO")) : 100000;
#define ONDA(T) do { if (t >= ODE && t < OATE) onda->dump((uint64_t)(T)); } while (0)
#else
#define ONDA(T) do { } while (0)
#endif
    top->clk = 0; top->clks = 0; top->rst = 1; top->rsts = 1; top->x = 0;
    for (int k = 0; k < 20; k++) { top->clk = 1; top->clks = 1; top->eval(); top->clk = 0; top->clks = 0; top->eval(); }
    top->rst = 0; top->rsts = 0;
    long long t = 0, copias = 0, fim = -1;
    long long porcanal[NC] = {0};
    long long tc = TC, ts = 3137;                    // the time of the next rising edge of each clock, ps
    int a0 = top->aceito_0, a2 = top->aceito_2, a3 = top->aceito_3;
    auto xin = [&](long long tt) { int c = tt % NC; long long b = tt / NC; const std::vector<uint16_t> &v = *seq[c]; return v[(b + off[c]) % v.size()]; };
    top->x = xin(0); top->eval();
    while (t < MAXC) {
        if (ts < tc) {                          // a rising edge of the clock of SAPHO
            if (top->sout_en & 1) { int32_t v = sx(top->sout, 18); fila.push_back(v); fprintf(fe, "W %lld %d\n", t, v); }
            if (top->sout_en & 2) fprintf(fe, "S %lld %d\n", t, (int)top->sout);
            top->clks = 1; top->eval(); ONDA(ts);
            top->clks = 0; top->eval(); ONDA(ts + TS / 2);
            ts += TS;
        } else {                                // the rising edge that ends cycle t
            if (top->d_valido) dq[top->d_slot].push_back(sx(top->d, WD));
            if (top->y_valido) { yq[top->y_slot].push_back(sx(top->ya, WYA)); yq[top->y_slot].push_back(sx(top->yb, WYB)); }
            int canal = top->canal;
            top->clk = 1; top->eval(); ONDA(tc);
            if (top->aceito_0 != a0) {
                a0 = top->aceito_0;
                long long t1 = t;                            // the first d of the channel the circuit sees after taking the request
                                                        // (gamma_trechos registers its inputs: in the next cycle it sees the d of this one)
                while (((t1 - LATD) % NC + NC) % NC != canal) t1++;
                fprintf(ft[canal], "C %lld\n", (t1 - LATD) / NC - 1);
                fprintf(fe, "C %lld %d\n", t, canal);
            }
            if (top->aceito_2 != a2) { a2 = top->aceito_2; fprintf(fe, "P %lld\n", t); }
            if (top->aceito_3 != a3) {
                a3 = top->aceito_3;
                long long u = t - LATD, n = u / NC + ((u % NC) >= canal ? 1 : 0);
                fprintf(fe, "K %lld %d\n", t, canal);
                fprintf(ft[canal], "T %lld\n", n);
                if ((long long)fila.size() < DOISM) { fprintf(stderr, "a copy with fewer than %d weights\n", DOISM); return 3; }
                for (long long q = fila.size() - DOISM; q < (long long)fila.size(); q++) fprintf(ft[canal], "W %lld %d\n", n, fila[q]);
                copias++;
                porcanal[canal]++;
                long long menor = porcanal[0];
                for (int c = 1; c < NC; c++) menor = std::min(menor, porcanal[c]);
                if (fim < 0 && menor >= COPIAS) fim = t + ORBS * NBC * NC;
            }
            top->clk = 0;
            t++;
            top->x = xin(t);
            top->eval(); ONDA(tc + TC / 2);
            tc += TC;
            for (int c = 0; c < NC; c++) {
                size_t n = std::min(dq[c].size(), yq[c].size() / 2);
                if (n >= 4096) {
                    for (size_t q = 0; q < n; q++) { buf[c].push_back(dq[c][q]); buf[c].push_back(yq[c][2 * q]); buf[c].push_back(yq[c][2 * q + 1]); }
                    dq[c].erase(dq[c].begin(), dq[c].begin() + n);
                    yq[c].erase(yq[c].begin(), yq[c].begin() + 2 * n);
                    fwrite(buf[c].data(), 4, buf[c].size(), fb[c]);
                    buf[c].clear();
                }
            }
            if (fim >= 0 && t >= fim) break;
        }
    }
    for (int c = 0; c < NC; c++) {
        size_t n = std::min(dq[c].size(), yq[c].size() / 2);
        for (size_t q = 0; q < n; q++) { buf[c].push_back(dq[c][q]); buf[c].push_back(yq[c][2 * q]); buf[c].push_back(yq[c][2 * q + 1]); }
        fwrite(buf[c].data(), 4, buf[c].size(), fb[c]);
        fclose(fb[c]); fclose(ft[c]);
    }
    fclose(fe);
#ifdef GAMMA_WAVE
    onda->close();
#endif
    fprintf(stderr, "cycles %lld copies %lld\n", t, copias);
    top->final();
    delete top;
    return 0;
}
