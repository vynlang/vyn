// O6b-M1 (Persephone): C++ reference for o6b_linux_layout.vyn.
//
// Headerless on purpose: the gate runs clang++ -target
// x86_64-unknown-linux-gnu on Windows, where target sysroot headers are not
// installed.  Vyn's `max_align_t` is the 16-byte `i128` spec type (vyn07.md),
// not glibc's `max_align_t`, so `__int128` stands in for it.

struct S1 { char a; long b; int c; void* p; };
struct S2 { char a; long long b; int c; void* p; };
struct S3 { char a; int b; char c; };
struct Inner { char x; long y; };
struct Outer { char a; Inner in; char b; };

#pragma pack(1)
struct Pk1 { char a; int b; long long c; };
#pragma pack(2)
struct Pk2 { char a; int b; long long c; };
#pragma pack(4)
struct Pk4 { char a; long long b; char c; };
#pragma pack()
struct PkDef { char a; long long b; };
struct WrapPk1 { char z; Pk1 p; };
struct Al { char a; __int128 b; char c; };

extern "C" long long t_prim_char_size() { return (long long)sizeof(char); }
extern "C" long long t_prim_char_align() { return (long long)alignof(char); }
extern "C" long long t_prim_short_size() { return (long long)sizeof(short); }
extern "C" long long t_prim_short_align() { return (long long)alignof(short); }
extern "C" long long t_prim_int_size() { return (long long)sizeof(int); }
extern "C" long long t_prim_int_align() { return (long long)alignof(int); }
extern "C" long long t_prim_long_size() { return (long long)sizeof(long); }
extern "C" long long t_prim_long_align() { return (long long)alignof(long); }
extern "C" long long t_prim_llong_size() { return (long long)sizeof(long long); }
extern "C" long long t_prim_llong_align() { return (long long)alignof(long long); }
extern "C" long long t_prim_float_size() { return (long long)sizeof(float); }
extern "C" long long t_prim_float_align() { return (long long)alignof(float); }
extern "C" long long t_prim_double_size() { return (long long)sizeof(double); }
extern "C" long long t_prim_double_align() { return (long long)alignof(double); }
extern "C" long long t_prim_ptr_size() { return (long long)sizeof(void*); }
extern "C" long long t_prim_ptr_align() { return (long long)alignof(void*); }
extern "C" long long t_prim_max_size() { return (long long)sizeof(__int128); }
extern "C" long long t_prim_max_align() { return (long long)alignof(__int128); }

extern "C" long long t_s1_size() { return (long long)sizeof(S1); }
extern "C" long long t_s1_align() { return (long long)alignof(S1); }
extern "C" long long t_s2_size() { return (long long)sizeof(S2); }
extern "C" long long t_s2_align() { return (long long)alignof(S2); }
extern "C" long long t_s3_size() { return (long long)sizeof(S3); }
extern "C" long long t_s3_align() { return (long long)alignof(S3); }
extern "C" long long t_inner_size() { return (long long)sizeof(Inner); }
extern "C" long long t_inner_align() { return (long long)alignof(Inner); }
extern "C" long long t_outer_size() { return (long long)sizeof(Outer); }
extern "C" long long t_outer_align() { return (long long)alignof(Outer); }
extern "C" long long t_pk1_size() { return (long long)sizeof(Pk1); }
extern "C" long long t_pk1_align() { return (long long)alignof(Pk1); }
extern "C" long long t_pk2_size() { return (long long)sizeof(Pk2); }
extern "C" long long t_pk2_align() { return (long long)alignof(Pk2); }
extern "C" long long t_pk4_size() { return (long long)sizeof(Pk4); }
extern "C" long long t_pk4_align() { return (long long)alignof(Pk4); }
extern "C" long long t_pkdef_size() { return (long long)sizeof(PkDef); }
extern "C" long long t_pkdef_align() { return (long long)alignof(PkDef); }
extern "C" long long t_wrap_size() { return (long long)sizeof(WrapPk1); }
extern "C" long long t_wrap_align() { return (long long)alignof(WrapPk1); }
extern "C" long long t_al_size() { return (long long)sizeof(Al); }
extern "C" long long t_al_align() { return (long long)alignof(Al); }

extern "C" long t_id_long(long x) { return x; }

// Force every struct type into the emitted IR (Vyn's t_touch locals do the
// same on its side).
extern "C" S1 use_S1(S1 x) { return x; }
extern "C" S2 use_S2(S2 x) { return x; }
extern "C" S3 use_S3(S3 x) { return x; }
extern "C" Inner use_Inner(Inner x) { return x; }
extern "C" Outer use_Outer(Outer x) { return x; }
extern "C" Pk1 use_Pk1(Pk1 x) { return x; }
extern "C" Pk2 use_Pk2(Pk2 x) { return x; }
extern "C" Pk4 use_Pk4(Pk4 x) { return x; }
extern "C" PkDef use_PkDef(PkDef x) { return x; }
extern "C" WrapPk1 use_WrapPk1(WrapPk1 x) { return x; }
extern "C" Al use_Al(Al x) { return x; }
