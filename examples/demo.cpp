// Vyn subset demo — lexing sample.
// Restrictions: no classes, no templates, no exceptions, no preprocessor.
#pragma vyn cnumber

extern "C" void* malloc(unsigned long n);
extern "C" void free(void* p);

// Test Lifetime Attributes
[[vyn::lt_def(a)]] const char* [[vyn::lt_ret(a)]] select_first(
    const char* x [[vyn::lt(a)]],
    const char* y [[vyn::lt(a)]]
) {
    return x;
}

// Test Unsafe Block and C API Allocation
void raw_alloc() {
    [[vyn::unsafe]] {
        void* p = malloc(1024);
        free(p);
    }
}

int main() {
    const char* a = "vyn";
    const char* b = "lang";
    const char* r = select_first(a, b);
    for (int i = 0; i < 3; ++i) {
        if (r != nullptr) {
            return 0;
        }
    }
    return 1;
}