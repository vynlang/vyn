// O6b-M3 (Persephone): C++ reference for o6b_m3_layout.vyn.
//
// Headerless for cross-target clang++ runs on Windows; the types and the
// `t_*` functions mirror the Vyn fixture one for one.

struct Plain { int a; char c; };
struct User { int a; char c; ~User() { } };
struct Ctor { int a; char c; Ctor() { } };
struct A { int a; virtual int fa() { return 1; } };
struct B { int b; virtual int fb() { return 2; } };
struct C : A, B { int c; int fb() override { return 3; } };
struct D : A { int d; };
struct Poly { int x; char c; virtual void f() { } };
struct DP : Poly { int z; };
struct NP { int n; };
struct DP2 : NP, Poly { char z; };
struct Empty { };
struct E2 : Empty { };
struct EB : Empty { int x; };
struct EmptyPoly { virtual void g() { } };
struct EB2 : EmptyPoly, Empty { int x; };
struct P { int x; char c; };
#pragma pack(1)
struct PkP { virtual void h() { } int x; char c; };
#pragma pack()
struct PD : P { char d; };
struct P2 { int x; char c; };
struct P2UD : P2 { int d; };
struct BigAlign { char c; virtual void b() { } };
struct DerivedBig : BigAlign { char e; };
struct DtorA { int a; virtual ~DtorA() { } };
struct DtorB { int b; virtual ~DtorB() { } };
struct DtorC : DtorA, DtorB { int d; virtual ~DtorC() { } };
struct DtorD : DtorA { int d; virtual ~DtorD() { } };
struct PureB { virtual int p() = 0; virtual ~PureB() { } };
struct PureD : PureB { int p() override { return 1; } ~PureD() { } };
struct KD : User { char d; };
struct KC : Ctor { char d; };

extern "C" long long t_Plain_size() { return (long long)sizeof(Plain); }
extern "C" long long t_Plain_align() { return (long long)alignof(Plain); }
extern "C" long long t_User_size() { return (long long)sizeof(User); }
extern "C" long long t_User_align() { return (long long)alignof(User); }
extern "C" long long t_Ctor_size() { return (long long)sizeof(Ctor); }
extern "C" long long t_Ctor_align() { return (long long)alignof(Ctor); }
extern "C" long long t_A_size() { return (long long)sizeof(A); }
extern "C" long long t_A_align() { return (long long)alignof(A); }
extern "C" long long t_B_size() { return (long long)sizeof(B); }
extern "C" long long t_B_align() { return (long long)alignof(B); }
extern "C" long long t_C_size() { return (long long)sizeof(C); }
extern "C" long long t_C_align() { return (long long)alignof(C); }
extern "C" long long t_D_size() { return (long long)sizeof(D); }
extern "C" long long t_D_align() { return (long long)alignof(D); }
extern "C" long long t_Poly_size() { return (long long)sizeof(Poly); }
extern "C" long long t_Poly_align() { return (long long)alignof(Poly); }
extern "C" long long t_DP_size() { return (long long)sizeof(DP); }
extern "C" long long t_DP_align() { return (long long)alignof(DP); }
extern "C" long long t_NP_size() { return (long long)sizeof(NP); }
extern "C" long long t_NP_align() { return (long long)alignof(NP); }
extern "C" long long t_DP2_size() { return (long long)sizeof(DP2); }
extern "C" long long t_DP2_align() { return (long long)alignof(DP2); }
extern "C" long long t_Empty_size() { return (long long)sizeof(Empty); }
extern "C" long long t_Empty_align() { return (long long)alignof(Empty); }
extern "C" long long t_E2_size() { return (long long)sizeof(E2); }
extern "C" long long t_E2_align() { return (long long)alignof(E2); }
extern "C" long long t_EB_size() { return (long long)sizeof(EB); }
extern "C" long long t_EB_align() { return (long long)alignof(EB); }
extern "C" long long t_EmptyPoly_size() { return (long long)sizeof(EmptyPoly); }
extern "C" long long t_EmptyPoly_align() { return (long long)alignof(EmptyPoly); }
extern "C" long long t_EB2_size() { return (long long)sizeof(EB2); }
extern "C" long long t_EB2_align() { return (long long)alignof(EB2); }
extern "C" long long t_P_size() { return (long long)sizeof(P); }
extern "C" long long t_P_align() { return (long long)alignof(P); }
extern "C" long long t_PkP_size() { return (long long)sizeof(PkP); }
extern "C" long long t_PkP_align() { return (long long)alignof(PkP); }
extern "C" long long t_PD_size() { return (long long)sizeof(PD); }
extern "C" long long t_PD_align() { return (long long)alignof(PD); }
extern "C" long long t_P2_size() { return (long long)sizeof(P2); }
extern "C" long long t_P2_align() { return (long long)alignof(P2); }
extern "C" long long t_P2UD_size() { return (long long)sizeof(P2UD); }
extern "C" long long t_P2UD_align() { return (long long)alignof(P2UD); }
extern "C" long long t_BigAlign_size() { return (long long)sizeof(BigAlign); }
extern "C" long long t_BigAlign_align() { return (long long)alignof(BigAlign); }
extern "C" long long t_DerivedBig_size() { return (long long)sizeof(DerivedBig); }
extern "C" long long t_DerivedBig_align() { return (long long)alignof(DerivedBig); }
extern "C" long long t_DtorA_size() { return (long long)sizeof(DtorA); }
extern "C" long long t_DtorA_align() { return (long long)alignof(DtorA); }
extern "C" long long t_DtorB_size() { return (long long)sizeof(DtorB); }
extern "C" long long t_DtorB_align() { return (long long)alignof(DtorB); }
extern "C" long long t_DtorC_size() { return (long long)sizeof(DtorC); }
extern "C" long long t_DtorC_align() { return (long long)alignof(DtorC); }
extern "C" long long t_DtorD_size() { return (long long)sizeof(DtorD); }
extern "C" long long t_DtorD_align() { return (long long)alignof(DtorD); }
extern "C" long long t_PureB_size() { return (long long)sizeof(PureB); }
extern "C" long long t_PureB_align() { return (long long)alignof(PureB); }
extern "C" long long t_PureD_size() { return (long long)sizeof(PureD); }
extern "C" long long t_PureD_align() { return (long long)alignof(PureD); }
extern "C" long long t_KD_size() { return (long long)sizeof(KD); }
extern "C" long long t_KD_align() { return (long long)alignof(KD); }
extern "C" long long t_KC_size() { return (long long)sizeof(KC); }
extern "C" long long t_KC_align() { return (long long)alignof(KC); }

extern "C" int t_touch() {
    Plain pl; User us; Ctor ct;
    A a; B b; C c; D d;
    Poly po; DP dp; NP np; DP2 dp2;
    E2 e2; EB eb; EB2 eb2;
    PkP pkp; PD pd; P2UD p2ud;
    DerivedBig db;
    DtorA dta; DtorB dtb; DtorC dtc; DtorD dtd;
    PureD pud;
    KD kd; KC kc;
    return 0;
}
