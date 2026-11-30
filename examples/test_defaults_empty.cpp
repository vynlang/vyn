// Test: empty init list with defaults
#pragma vyn cnumber

struct Defaults {
    int a = 111;
    int b = 222;
};

extern "C" int printf(const char* fmt, ...);

int main() {
    Defaults d = {};
    printf("defaults: %d %d\n", d.a, d.b);
    return 0;
}
