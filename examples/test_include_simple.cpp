// Test #include + LLVM IR emission (P1.1, no include guards yet).
#pragma vyn cnumber
//
// Run:
//   vyn -I examples examples\test_include_simple.cpp --llvm
//   vyn -I examples -o examples\test_include_simple.i examples\test_include_simple.cpp

#include "vyn_simple.h"

int main() {
    return 0;
}
