#include "cpp_lib.h"
#ifdef CXX_BRIDGE
#define LINKAGE
#else
#define LINKAGE extern "C"
#endif
LINKAGE uint64_t cpp_step(uint64_t x) { return x * 3u + 1u; }
LINKAGE uint64_t cpp_native(uint64_t n) {
    uint64_t x = 1;
    uint64_t sum = 0;
    for (uint64_t i = 0; i < n; ++i) {
        x = (x * 1103515245u + 12345u) & 2147483647u;
        sum += x & 255u;
    }
    return sum;
}
