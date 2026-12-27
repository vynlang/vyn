#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include "cpp_lib.h"

struct CppStep {
    virtual uint64_t cpp_step(uint64_t x) { return x * 3u + 1u; }
};

struct Host {
    virtual uint64_t host_step(uint64_t x);
    virtual uint64_t host_native(uint64_t n);
    virtual uint64_t host_bench_h2c(uint64_t n);
};

extern "C" Host* host_make(uint64_t cpp_addr);
extern "C" void host_drop(uint64_t addr);

static Host* g_host = nullptr;
static CppStep g_cpp;

static uint64_t cpp_bench_c2h(uint64_t n) {
    uint64_t x = 1;
    uint64_t sum = 0;
    for (uint64_t i = 0; i < n; ++i) {
        x = g_host->host_step(x);
        sum += x;
    }
    return sum;
}

static double now_ms() {
    using clock = std::chrono::steady_clock;
    return std::chrono::duration<double, std::milli>(clock::now().time_since_epoch()).count();
}

static uint64_t run_host_native(uint64_t n) { return g_host->host_native(n); }
static uint64_t run_cpp_native(uint64_t n) { return cpp_native(n); }
static uint64_t run_h2c(uint64_t n) { return g_host->host_bench_h2c(n); }
static uint64_t run_c2h(uint64_t n) { return cpp_bench_c2h(n); }

static void measure(const char* name, int reps, uint64_t (*fn)(uint64_t), uint64_t n) {
    double best = 1e300;
    uint64_t out = 0;
    for (int r = 0; r < reps; ++r) {
        double t0 = now_ms();
        out = fn(n);
        double dt = now_ms() - t0;
        if (dt < best) best = dt;
    }
    std::printf("workload %s ms=%.4f checksum=%llu\n", name, best, (unsigned long long)out);
}

static int harness_run(uint64_t native_n, uint64_t call_n) {
    std::printf("config native_n=%llu call_n=%llu\n", (unsigned long long)native_n, (unsigned long long)call_n);
    measure("native_host", 5, run_host_native, native_n);
    measure("native_cpp", 5, run_cpp_native, native_n);
    measure("host_to_cpp", 5, run_h2c, call_n);
    measure("cpp_to_host", 5, run_c2h, call_n);
    std::fflush(stdout);
    return 0;
}

int main(int argc, char** argv) {
    uint64_t native_n = argc > 1 ? std::strtoull(argv[1], nullptr, 10) : 50000000ull;
    uint64_t call_n = argc > 2 ? std::strtoull(argv[2], nullptr, 10) : 50000000ull;
    g_host = host_make(reinterpret_cast<uint64_t>(&g_cpp));
    if (g_host == nullptr) return 2;
    int rc = harness_run(native_n, call_n);
    host_drop(reinterpret_cast<uint64_t>(g_host));
    return rc;
}
