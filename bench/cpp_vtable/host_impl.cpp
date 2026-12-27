#include <cstdint>
struct StepIface {
    virtual uint64_t cpp_step(uint64_t x) = 0;
};
struct HostImpl {
    uint64_t seed;
    StepIface* iface;
    HostImpl() : seed(1), iface(nullptr) {}
    virtual uint64_t host_step(uint64_t x) { return x * 3u + 1u; }
    virtual uint64_t host_native(uint64_t n) {
        uint64_t x = 1, sum = 0;
        for (uint64_t i = 0; i < n; ++i) {
            x = (x * 1103515245u + 12345u) & 2147483647u;
            sum += x & 255u;
        }
        return sum;
    }
    virtual uint64_t host_bench_h2c(uint64_t n) {
        uint64_t x = 1, sum = 0;
        for (uint64_t i = 0; i < n; ++i) {
            x = iface->cpp_step(x);
            sum += x;
        }
        return sum;
    }
};
extern "C" void* host_make(void* iface) {
    HostImpl* h = new HostImpl();
    h->iface = static_cast<StepIface*>(iface);
    return h;
}
extern "C" void host_drop(void* p) {
    delete static_cast<HostImpl*>(p);
}
