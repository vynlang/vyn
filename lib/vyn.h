// vyn/lib/vyn.h — standard header for the Vyn subset.
//
// This file provides declarations that Vyn programs can pull in via
// `#include <vyn.h>`. It is processed by the vyn preprocessor and
// compiled as Vyn source code.
//
// 8.5: vyn::print / vyn::println — type-aware printing (no printf needed).
//       These are resolved as builtins by both the interpreter and codegen.
//
// Note: vyn::string, vyn::vector<T>, and vyn::result<T,E> are planned
// but require additional language features (templates in headers, const
// methods, inline functions) that are not yet fully supported.

#ifndef VYN_LIB_VYN_H
#define VYN_LIB_VYN_H

// --- C runtime linkage (for codegen mode) ---
extern "C" {
    void* malloc(unsigned long n);
    void free(void* p);
    void vyn_print_int(int v);
    void vyn_print_float(double v);
    void vyn_print_str(const char* s);
    void vyn_print_char(char c);
    void vyn_println_int(int v);
    void vyn_println_float(double v);
    void vyn_println_str(const char* s);
    void vyn_println_char(char c);
}

int vyn_version();

#endif  // VYN_LIB_VYN_H
