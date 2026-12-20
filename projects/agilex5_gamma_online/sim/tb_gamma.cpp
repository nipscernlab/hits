// The testbench of one channel under Verilator (gamma_sistema: the circuit and the SAPHO processor, two clocks).
// It feeds the samples of a sequence (unsigned 16-bit little-endian, one per BC, repeated around when it ends) and writes
//   <out>.bin   per sample, three 32-bit integers: d (1/16 ADC), the amplitude output and the phase output (1/16 ADC), read in the
//                 cycle of the sample, before the clock edge that ends it;
//   <out>.txt   the events, with the index n of the sample in progress:
//                   C n     the circuit takes a toma(0) at the edge that ends sample n + 1: gamma_trechos registers its inputs,
//                           so the first sample it sees after taking the request is n + 1, and the stretch starts at the
//                           first BCID 0 after n (gamma_test.py confere)
//                   T n     the circuit takes a toma(2) (the start of the window of the long gap)
//                   W n v   SAPHO writes the weight v with out(0)
// Usage: Vgamma_sistema <seq.bin> <out> <period of SAPHO, ps> <exchanges> <max samples> <WD> <WYA> <WYB> <2 M> [period of the samples, ps]
//   the period of the samples is 25000 ps unless given (an exact ratio of the two clocks, e.g. 25003 and 18184 = 11/8).
//   it stops after <exchanges> complete exchanges of weights (2 M writes each, M read from the count of the first) plus one orbit, or
//   after <max samples> samples.
#include <cstdint>  // long long throughout: the times in ps pass 2^31 (long is 32 bits on Windows)
#include <cstdio>
#include <cstdlib>
#include <vector>
#include "Vgamma_sistema.h"
#include "verilated.h"

double sc_time_stamp() { return 0; }  // the legacy time hook some builds of Verilator still link to

static int32_t sx(uint32_t v, int bits) { return (int32_t)(v << (32 - bits)) >> (32 - bits); }

int main(int argc, char **argv) {
    Verilated::commandArgs(argc, argv);
    if (argc < 10) { fprintf(stderr, "usage: %s seq.bin out period_ps exchanges max_samples WD WYA WYB 2M\n", argv[0]); return 2; }
    FILE *fs = fopen(argv[1], "rb");
    if (!fs) { perror(argv[1]); return 2; }
    std::vector<uint16_t> seq;
    { uint16_t b[65536]; size_t r; while ((r = fread(b, 2, 65536, fs)) > 0) seq.insert(seq.end(), b, b + r); fclose(fs); }
    std::string base = argv[2];
    const long long TS = atoll(argv[3]), TROCAS = atoll(argv[4]), MAXN = atoll(argv[5]);
    const int WD = atoi(argv[6]), WYA = atoi(argv[7]), WYB = atoi(argv[8]), DOISM = atoi(argv[9]);
    const long long T40 = argc > 10 ? atoll(argv[10]) : 25000;
    FILE *fb = fopen((base + ".bin").c_str(), "wb"), *ft = fopen((base + ".txt").c_str(), "w");
    Vgamma_sistema *top = new Vgamma_sistema;
    top->clk = 0; top->clks = 0; top->rst = 1; top->rsts = 1; top->x = 0;
    for (int k = 0; k < 20; k++) { top->clk = 1; top->clks = 1; top->eval(); top->clk = 0; top->clks = 0; top->eval(); }
    top->rst = 0; top->rsts = 0;
    long long n = 0, escritas = 0, fim = -1;
    long long t40 = T40, ts = 3137;                 // the time of the next rising edge of each clock, ps
    int a0 = top->aceito_0, a2 = top->aceito_2;
    std::vector<int32_t> buf; buf.reserve(3 << 16);
    top->x = seq[0]; top->eval();
    while (n < MAXN) {
        if (ts < t40) {                        // a rising edge of the clock of SAPHO
            if (top->sout_en) { fprintf(ft, "W %lld %d\n", n, sx(top->sout, 18)); escritas++; }   // the queue takes it at this edge
            top->clks = 1; top->eval();
            top->clks = 0; top->eval();
            ts += TS;
        } else {                               // the rising edge that ends sample n
            buf.push_back(sx(top->d, WD)); buf.push_back(sx(top->ya, WYA)); buf.push_back(sx(top->yb, WYB));
            if (buf.size() >= (3u << 16)) { fwrite(buf.data(), 4, buf.size(), fb); buf.clear(); }
            top->clk = 1; top->eval();
            if (top->aceito_0 != a0) { a0 = top->aceito_0; fprintf(ft, "C %lld\n", n - 1); }
            if (top->aceito_2 != a2) { a2 = top->aceito_2; fprintf(ft, "T %lld\n", n); }
            top->clk = 0;
            n++;
            top->x = seq[n % seq.size()];
            top->eval();
            t40 += T40;
            if (fim < 0 && escritas >= TROCAS * DOISM) fim = n + 3564;
            if (fim >= 0 && n >= fim) break;
        }
    }
    fwrite(buf.data(), 4, buf.size(), fb);
    fclose(fb); fclose(ft);
    fprintf(stderr, "samples %lld writes %lld\n", n, escritas);
    top->final();
    delete top;
    return 0;
}
