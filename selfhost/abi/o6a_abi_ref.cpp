// O6a (Demeter): C++ reference for o6a_abi_layout.vyn.
//
// Compiled by `clang++ -target x86_64-pc-windows-msvc`.  It prints the same
// lines as the Vyn fixture so the native Vyn output can be compared byte for
// byte against the MSVC ABI geometry.
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <new>

struct S1 { char a; long b; int c; void* p; };
struct S2 { char a; long long b; int c; void* p; };
struct S3 { char a; int b; char c; };
struct Inner { char x; long y; };
struct Outer { char a; Inner in; char b; };

struct P {
    virtual int f() { return 7; }
    int x;
    char c;
};

struct A {
    virtual int fa() { return 1; }
    int a;
};

struct B {
    virtual int fb() { return 2; }
    int b;
};

struct C : public A, public B { int c; };

// O6a: `#pragma pack` layout cases.
#pragma pack(1)
struct Pk1 { char a; int b; long long c; };
#pragma pack(2)
struct Pk2 { char a; int b; long long c; };
#pragma pack(4)
struct Pk4 { char a; long long b; char c; };
#pragma pack()
struct PkDef { char a; long long b; };
#pragma pack(push, 2)
struct PkStack2 { char a; long long b; };
#pragma pack(push, pk4, 4)
struct PkStack4 { char a; long long b; };
#pragma pack(pop, pk4)
struct PkAfterId { char a; long long b; };
#pragma pack(pop)
struct PkAfterPop { char a; long long b; };
#pragma pack(1)
#pragma pack(pop)
#pragma pack(3)
struct PkStay1 { char a; long long b; };
#pragma pack()
struct WrapPk1 { char z; Pk1 p; };
#pragma pack(1)
struct PkV {
    virtual int f() { return 3; }
    int x;
    char c;
};
#pragma pack(1)
struct PkB : public A { char c; };
#pragma pack()

static std::size_t offset_of(const void* base, const void* field) {
    return static_cast<std::size_t>(static_cast<const char*>(field) -
                                   static_cast<const char*>(base));
}

template <class T>
static void print_vptrs(const char* name) {
    alignas(T) unsigned char buf[sizeof(T)] = {};
    // The buffer is zero-initialised before placement new; the constructor
    // writes only the vtable pointers, so every field stays zero and padding
    // is already zero.
    new (buf) T();
    int count = 0;
    long offs[2] = { -1, -1 };
    for (std::size_t off = 0; off + 8 <= sizeof(T); off += 8) {
        std::uint64_t w = 0;
        const unsigned char* p = buf + off;
        for (int k = 0; k < 8; ++k) w |= static_cast<std::uint64_t>(p[k]) << (8 * k);
        if (w != 0) {
            if (count < 2) offs[count] = static_cast<long>(off);
            ++count;
        }
    }
    std::printf("vptr %s count=%d\n", name, count);
    std::printf("vptr %s.0 offset=%ld\n", name, offs[0]);
    std::printf("vptr %s.1 offset=%ld\n", name, offs[1]);
}

int main() {
    std::printf("prim char sizeof=%zu align=%zu\n", sizeof(char), alignof(char));
    std::printf("prim short sizeof=%zu align=%zu\n", sizeof(short), alignof(short));
    std::printf("prim int sizeof=%zu align=%zu\n", sizeof(int), alignof(int));
    std::printf("prim long sizeof=%zu align=%zu\n", sizeof(long), alignof(long));
    std::printf("prim longlong sizeof=%zu align=%zu\n", sizeof(long long), alignof(long long));
    std::printf("prim float sizeof=%zu align=%zu\n", sizeof(float), alignof(float));
    std::printf("prim double sizeof=%zu align=%zu\n", sizeof(double), alignof(double));
    std::printf("prim ptr sizeof=%zu align=%zu\n", sizeof(void*), alignof(void*));
    std::printf("prim max_align_t sizeof=%zu align=%zu\n", sizeof(max_align_t), alignof(max_align_t));

    S1 s1 = {};
    std::printf("struct S1 sizeof=%zu align=%zu\n", sizeof(S1), alignof(S1));
    std::printf("field S1.a offset=%zu\n", offset_of(&s1, &s1.a));
    std::printf("field S1.b offset=%zu\n", offset_of(&s1, &s1.b));
    std::printf("field S1.c offset=%zu\n", offset_of(&s1, &s1.c));
    std::printf("field S1.p offset=%zu\n", offset_of(&s1, &s1.p));

    S2 s2 = {};
    std::printf("struct S2 sizeof=%zu align=%zu\n", sizeof(S2), alignof(S2));
    std::printf("field S2.a offset=%zu\n", offset_of(&s2, &s2.a));
    std::printf("field S2.b offset=%zu\n", offset_of(&s2, &s2.b));
    std::printf("field S2.c offset=%zu\n", offset_of(&s2, &s2.c));
    std::printf("field S2.p offset=%zu\n", offset_of(&s2, &s2.p));

    S3 s3 = {};
    std::printf("struct S3 sizeof=%zu align=%zu\n", sizeof(S3), alignof(S3));
    std::printf("field S3.a offset=%zu\n", offset_of(&s3, &s3.a));
    std::printf("field S3.b offset=%zu\n", offset_of(&s3, &s3.b));
    std::printf("field S3.c offset=%zu\n", offset_of(&s3, &s3.c));

    Inner in = {};
    std::printf("struct Inner sizeof=%zu align=%zu\n", sizeof(Inner), alignof(Inner));
    std::printf("field Inner.x offset=%zu\n", offset_of(&in, &in.x));
    std::printf("field Inner.y offset=%zu\n", offset_of(&in, &in.y));

    Outer o = {};
    std::printf("struct Outer sizeof=%zu align=%zu\n", sizeof(Outer), alignof(Outer));
    std::printf("field Outer.a offset=%zu\n", offset_of(&o, &o.a));
    std::printf("field Outer.in offset=%zu\n", offset_of(&o, &o.in));
    std::printf("field Outer.in.x offset=%zu\n", offset_of(&o, &o.in.x));
    std::printf("field Outer.in.y offset=%zu\n", offset_of(&o, &o.in.y));
    std::printf("field Outer.b offset=%zu\n", offset_of(&o, &o.b));

    P p = {};
    std::printf("struct P sizeof=%zu align=%zu\n", sizeof(P), alignof(P));
    std::printf("field P.x offset=%zu\n", offset_of(&p, &p.x));
    std::printf("field P.c offset=%zu\n", offset_of(&p, &p.c));
    print_vptrs<P>("P");

    C c = {};
    std::printf("struct C sizeof=%zu align=%zu\n", sizeof(C), alignof(C));
    std::printf("field C.a offset=%zu\n", offset_of(&c, &c.a));
    std::printf("field C.b offset=%zu\n", offset_of(&c, &c.b));
    std::printf("field C.c offset=%zu\n", offset_of(&c, &c.c));
    print_vptrs<C>("C");

    Pk1 pk1 = {};
    std::printf("struct Pk1 sizeof=%zu align=%zu\n", sizeof(Pk1), alignof(Pk1));
    std::printf("field Pk1.a offset=%zu\n", offset_of(&pk1, &pk1.a));
    std::printf("field Pk1.b offset=%zu\n", offset_of(&pk1, &pk1.b));
    std::printf("field Pk1.c offset=%zu\n", offset_of(&pk1, &pk1.c));

    Pk2 pk2 = {};
    std::printf("struct Pk2 sizeof=%zu align=%zu\n", sizeof(Pk2), alignof(Pk2));
    std::printf("field Pk2.a offset=%zu\n", offset_of(&pk2, &pk2.a));
    std::printf("field Pk2.b offset=%zu\n", offset_of(&pk2, &pk2.b));
    std::printf("field Pk2.c offset=%zu\n", offset_of(&pk2, &pk2.c));

    Pk4 pk4 = {};
    std::printf("struct Pk4 sizeof=%zu align=%zu\n", sizeof(Pk4), alignof(Pk4));
    std::printf("field Pk4.a offset=%zu\n", offset_of(&pk4, &pk4.a));
    std::printf("field Pk4.b offset=%zu\n", offset_of(&pk4, &pk4.b));
    std::printf("field Pk4.c offset=%zu\n", offset_of(&pk4, &pk4.c));

    PkDef pkd = {};
    std::printf("struct PkDef sizeof=%zu align=%zu\n", sizeof(PkDef), alignof(PkDef));
    std::printf("field PkDef.a offset=%zu\n", offset_of(&pkd, &pkd.a));
    std::printf("field PkDef.b offset=%zu\n", offset_of(&pkd, &pkd.b));

    PkStack2 pks2 = {};
    std::printf("struct PkStack2 sizeof=%zu align=%zu\n", sizeof(PkStack2), alignof(PkStack2));
    std::printf("field PkStack2.a offset=%zu\n", offset_of(&pks2, &pks2.a));
    std::printf("field PkStack2.b offset=%zu\n", offset_of(&pks2, &pks2.b));

    PkStack4 pks4 = {};
    std::printf("struct PkStack4 sizeof=%zu align=%zu\n", sizeof(PkStack4), alignof(PkStack4));
    std::printf("field PkStack4.a offset=%zu\n", offset_of(&pks4, &pks4.a));
    std::printf("field PkStack4.b offset=%zu\n", offset_of(&pks4, &pks4.b));

    PkAfterId pkai = {};
    std::printf("struct PkAfterId sizeof=%zu align=%zu\n", sizeof(PkAfterId), alignof(PkAfterId));
    std::printf("field PkAfterId.a offset=%zu\n", offset_of(&pkai, &pkai.a));
    std::printf("field PkAfterId.b offset=%zu\n", offset_of(&pkai, &pkai.b));

    PkAfterPop pkap = {};
    std::printf("struct PkAfterPop sizeof=%zu align=%zu\n", sizeof(PkAfterPop), alignof(PkAfterPop));
    std::printf("field PkAfterPop.a offset=%zu\n", offset_of(&pkap, &pkap.a));
    std::printf("field PkAfterPop.b offset=%zu\n", offset_of(&pkap, &pkap.b));

    PkStay1 pks1 = {};
    std::printf("struct PkStay1 sizeof=%zu align=%zu\n", sizeof(PkStay1), alignof(PkStay1));
    std::printf("field PkStay1.a offset=%zu\n", offset_of(&pks1, &pks1.a));
    std::printf("field PkStay1.b offset=%zu\n", offset_of(&pks1, &pks1.b));

    WrapPk1 wpk = {};
    std::printf("struct WrapPk1 sizeof=%zu align=%zu\n", sizeof(WrapPk1), alignof(WrapPk1));
    std::printf("field WrapPk1.z offset=%zu\n", offset_of(&wpk, &wpk.z));
    std::printf("field WrapPk1.p offset=%zu\n", offset_of(&wpk, &wpk.p));
    std::printf("field WrapPk1.p.a offset=%zu\n", offset_of(&wpk, &wpk.p.a));
    std::printf("field WrapPk1.p.b offset=%zu\n", offset_of(&wpk, &wpk.p.b));
    std::printf("field WrapPk1.p.c offset=%zu\n", offset_of(&wpk, &wpk.p.c));

    PkV pkv = {};
    std::printf("struct PkV sizeof=%zu align=%zu\n", sizeof(PkV), alignof(PkV));
    std::printf("field PkV.x offset=%zu\n", offset_of(&pkv, &pkv.x));
    std::printf("field PkV.c offset=%zu\n", offset_of(&pkv, &pkv.c));

    PkB pkb = {};
    std::printf("struct PkB sizeof=%zu align=%zu\n", sizeof(PkB), alignof(PkB));
    std::printf("field PkB.a offset=%zu\n", offset_of(&pkb, &pkb.a));
    std::printf("field PkB.c offset=%zu\n", offset_of(&pkb, &pkb.c));

    return 0;
}
