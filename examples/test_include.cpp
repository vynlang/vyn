// Test preprocessor #include expansion (P1.1).
#pragma vyn cnumber
//
// Two forms are exercised:
//   - `#include "vyn_local.h"` : relative to this file's directory.
//   - `#include <vyn.h>`       : resolved via -I lib/.
//
// After preprocessing, the resulting token stream should parse cleanly and
// emit LLVM IR. Run with:
//   vyn -I lib examples/test_include.cpp --llvm
//   vyn -I lib -o examples/test_include.i examples/test_include.cpp
//
// Then verify the expanded text with a C++ compiler, e.g.:
//   clang++ -std=c++23 examples/test_include.i -o /tmp/a.out

#include "vyn_local.h"
#include <vyn.h>

int vyn_version() {
    return 1;
}

int main() {
    vyn_local_init();
    return vyn_version();
}
