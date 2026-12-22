// O6a (Demeter): C++ interop fixture — MSVC C++ side.
//
// Compiled with `clang++ -target x86_64-pc-windows-msvc -std=c++17 -c` and
// linked against the Vyn fixture object, the std module objects and rt.obj.
// This file uses no Vyn header and no C shim: it declares the Vyn C ABI entry
// points and the mirrored data/vtable layout directly.
//
// The mirror declares Vyn's `vector<int32>` layout, not `std::vector`'s
// 24-byte triple-pointer layout: Vyn's type is `{ T* data_; uint64 len_;
// uint64 cap_; Arena arena_ { uint64 head_; } }` = 32 bytes.
#include <cstddef>
#include <cstdint>
#include <cstdio>

struct VecArena {
    uint64_t head_;
};

struct VecI32 {
    int32_t* data_;
    uint64_t len_;
    uint64_t cap_;
    VecArena arena_;
};

static_assert(sizeof(VecArena) == 8, "VecArena must be one pointer");
static_assert(sizeof(VecI32) == 32, "VecI32 must match Vyn vector<int32>");
static_assert(offsetof(VecI32, data_) == 0, "data_ offset");
static_assert(offsetof(VecI32, len_) == 8, "len_ offset");
static_assert(offsetof(VecI32, cap_) == 16, "cap_ offset");
static_assert(offsetof(VecI32, arena_) == 24, "arena_ offset");

extern "C" uint64_t vec_sizeof();
extern "C" VecI32* vec_make();
extern "C" void vec_push(VecI32* v, int32_t x);
extern "C" uint64_t vec_len(VecI32* v);
extern "C" int32_t vec_get(VecI32* v, uint64_t i);
extern "C" void vec_drop(VecI32* v);

// MSVC x64 object layout: vptr at 0, x at 8; the first two virtual slots are
// value and extra.  The methods are declaration-only here: the vtable and the
// bodies come from the Vyn object, and C++ dispatches through the vptr.
struct VShape {
    int32_t x;
    virtual int32_t value();
    virtual int32_t extra();
};

extern "C" VShape* vshape_make(int32_t x);
extern "C" VShape* vsquare_make(int32_t side);

int main() {
    bool ok = true;

    VecI32* v = vec_make();
    if (v == nullptr) {
        std::printf("vec_make=null\n");
        return 1;
    }
    vec_push(v, 10);
    vec_push(v, 20);
    vec_push(v, 30);

    const uint64_t sz = vec_sizeof();
    const uint64_t len = v->len_;
    const uint64_t len_fn = vec_len(v);
    const bool cap_ok = v->cap_ >= 3;
    const bool data_ok = v->data_ != nullptr && v->data_[0] == 10 &&
                         v->data_[1] == 20 && v->data_[2] == 30;
    const int32_t sum = (v->data_ != nullptr)
                            ? v->data_[0] + v->data_[1] + v->data_[2]
                            : 0;
    const bool arena_ok = v->arena_.head_ != 0;
    const int32_t get1 = vec_get(v, 1);

    std::printf("sizeof=%llu\n", static_cast<unsigned long long>(sz));
    std::printf("len=%llu\n", static_cast<unsigned long long>(len));
    std::printf("cap_at_least_3=%d\n", cap_ok ? 1 : 0);
    std::printf("data=%d,%d,%d\n", v->data_[0], v->data_[1], v->data_[2]);
    std::printf("sum=%d\n", sum);
    std::printf("arena_nonzero=%d\n", arena_ok ? 1 : 0);
    std::printf("get1=%d\n", get1);

    ok = ok && (sz == sizeof(VecI32)) && (len == 3) && (len_fn == 3) &&
         cap_ok && data_ok && (sum == 60) && arena_ok && (get1 == 20);

    vec_drop(v);

    VShape* s = vshape_make(41);
    const int32_t vx = s->x;
    const int32_t vv = s->value();
    const int32_t ve = s->extra();

    std::printf("vshape_x=%d\n", vx);
    std::printf("vshape_value=%d\n", vv);
    std::printf("vshape_extra=%d\n", ve);

    ok = ok && (vx == 41) && (vv == 42) && (ve == 43);

    VShape* q = vsquare_make(7);
    const int32_t qv = q->value();
    const int32_t qe = q->extra();

    std::printf("vsquare_value=%d\n", qv);
    std::printf("vsquare_extra=%d\n", qe);

    ok = ok && (qv == 49) && (qe == 9);

    std::printf("interop: %s\n", ok ? "PASS" : "FAIL");
    return ok ? 0 : 1;
}
