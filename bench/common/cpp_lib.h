#pragma once
#include <stdint.h>
#ifdef __cplusplus
#ifndef CXX_BRIDGE
extern "C" {
#endif
#endif
uint64_t cpp_step(uint64_t x);
uint64_t cpp_native(uint64_t n);
#ifdef __cplusplus
#ifndef CXX_BRIDGE
}
#endif
#endif
