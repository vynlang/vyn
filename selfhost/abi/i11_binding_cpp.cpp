// I11: C++ half of the two-way binding fixture.  Compiled with the MSVC ABI
// (clang++ -target x86_64-pc-windows-msvc, cl.exe) and the Itanium ABI
// (clang++, g++) with no source changes.  It calls Vyn's mangled free
// functions, value-returned struct, non-virtual class constructor/destructor
// and member function, and virtual methods / RTTI through Vyn's vtables.

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <typeinfo>

struct Pair { int64_t a; int64_t b; };
struct CppPoint { int32_t x; int32_t y; };
struct CppCounter {
    int32_t n;
    CppCounter(int32_t start);
    ~CppCounter();
    int32_t bump(int32_t by);
    int32_t value() const;
};
CppCounter::CppCounter(int32_t start) : n(start) {}
CppCounter::~CppCounter() {}
int32_t CppCounter::bump(int32_t by) { n += by; return n; }
int32_t CppCounter::value() const { return n; }

int64_t cpp_step(int64_t x) { return x * 5 + 2; }
Pair cpp_pair_add(Pair p, int64_t k) { return Pair{ p.a + k, p.b - k }; }
CppPoint cpp_point_make(int32_t x, int32_t y) { return CppPoint{ x + y, x - y }; }

// Non-extern Vyn functions: the compiler mangles these with the platform ABI
// (?host_step@@YA_K_K@Z on Win64, _Z9host_stepm on Linux).
uint64_t host_step(uint64_t x);
Pair vyn_pair_add(Pair p, int64_t k);
struct VynNum { int32_t v; VynNum(); ~VynNum(); int32_t add(int32_t x); };

extern "C" {
uint64_t vshape_make(int32_t x);
uint64_t vsquare_make(int32_t side);
int64_t vyn_exercise_cpp(int64_t x);
}

struct ShapeMirror {
    int32_t x;
    virtual int32_t value();
    virtual int32_t extra();
};

static bool contains(const char* s, const char* needle) {
    return s != nullptr && std::strstr(s, needle) != nullptr;
}

int main() {
    std::setvbuf(stdout, nullptr, _IONBF, 0);
    bool ok = true;

    // Vyn free function (mangled C++ symbol).
    std::printf("host_step=%llu\n", (unsigned long long)host_step(7));
    ok = ok && host_step(7) == 22;

    // Vyn struct returned by value.
    Pair p{10, 20};
    Pair q = vyn_pair_add(p, 5);
    std::printf("pair=%lld,%lld\n", (long long)q.a, (long long)q.b);
    ok = ok && q.a == 15 && q.b == 15;

    // Vyn class constructor, member function and destructor.
    VynNum n;
    int32_t n1 = n.add(4);
    int32_t n2 = n.add(6);
    std::printf("vynnum=%d,%d\n", n1, n2);
    ok = ok && n1 == 4 && n2 == 10;

    // Vyn calling C++ free/member/ctor/dtor and struct-by-value both ways.
    int64_t ex = vyn_exercise_cpp(4);
    std::printf("exercise=%lld\n", (long long)ex);
    ok = ok && ex == 1652615;

    // Vyn vtables: base implementation and derived override.
    ShapeMirror* a = reinterpret_cast<ShapeMirror*>(vshape_make(41));
    ShapeMirror* b = reinterpret_cast<ShapeMirror*>(vsquare_make(8));
    int32_t av = a->value(), ae = a->extra();
    int32_t bv = b->value(), be = b->extra();
    std::printf("shape=%d,%d,%d,%d\n", av, ae, bv, be);
    ok = ok && av == 42 && ae == 43 && bv == 64 && be == 10;

    // Vyn RTTI through typeid on the polymorphic objects.
    const std::type_info& ta = typeid(*a);
    const std::type_info& tb = typeid(*b);
    bool name_a = contains(ta.name(), "VShape");
    bool name_b = contains(tb.name(), "VSquare");
    bool distinct = !(ta == tb);
    std::printf("rtti=%d,%d,%d\n", name_a ? 1 : 0, name_b ? 1 : 0, distinct ? 1 : 0);
    ok = ok && name_a && name_b && distinct;

    std::printf("binding: %s\n", ok ? "PASS" : "FAIL");
    return ok ? 0 : 1;
}
