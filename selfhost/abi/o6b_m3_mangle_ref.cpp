// O6b-M3 (Persephone): C++ reference for o6b_m3_mangle.vyn.
//
// Headerless so clang++ can compile it for x86_64-unknown-linux-gnu without a
// Linux sysroot; the aliases stand in for <cstdint>.

typedef int int32_t;
typedef long long int64_t;

int32_t free_add(int32_t a, int32_t b) noexcept { return a + b; }
int32_t trailing_mul(int32_t a, int32_t b) noexcept { return a * b; }

template <typename T>
T tpl_id(T x) noexcept { return x; }

struct Counter {
    int32_t v;
    Counter() noexcept { this->v = 0; }
    Counter(int32_t x) noexcept : v(x) { }
    ~Counter() noexcept { }
    int32_t get() const noexcept { return this->v; }
    void set(int32_t x) noexcept { this->v = x; }
    int32_t twice() const noexcept { return this->v * 2; }
    template <typename U>
    int32_t take(U x) noexcept { return this->v; }
};

struct Base {
    int32_t v;
    virtual int32_t value() const noexcept { return this->v; }
};

struct Derived : public Base {
    int32_t w;
    int32_t value() const noexcept override { return this->v + this->w; }
};

struct Vec2 {
    int32_t x;
    int32_t y;
    Vec2 operator+(Vec2 other) {
        Vec2 r;
        r.x = this->x + other.x;
        r.y = this->y + other.y;
        return r;
    }
    bool operator==(Vec2 other) {
        return this->x == other.x && this->y == other.y;
    }
};

template <typename T> struct Box {
    T v;
    T get() { return this->v; }
};
template <typename T> struct Wrap {
    T inner;
};
template <typename T> struct Other {
    T v;
};
int32_t box_take(Box<int32_t> b) { return b.get(); }
int32_t other_take(Other<int32_t> o) { return o.v; }
Box<int32_t> box_give(int32_t x) {
    Box<int32_t> b;
    b.v = x;
    return b;
}
int32_t wrap_take(Wrap<Box<int32_t>> w) { return w.inner.v; }

int main() {
    if (free_add(2, 3) != 5) { return 1; }
    if (trailing_mul(3, 4) != 12) { return 2; }
    if (tpl_id(9) != 9) { return 3; }
    Counter c(10);
    c.set(11);
    if (c.get() != 11) { return 4; }
    if (c.twice() != 22) { return 5; }
    if (c.take<int32_t>(1) != 11) { return 6; }
    Derived d;
    d.v = 3;
    d.w = 4;
    Base& b = d;
    if (b.value() != 7) { return 7; }
    Vec2 a; a.x = 1; a.y = 2;
    Vec2 q; q.x = 3; q.y = 4;
    Vec2 s = a + q;
    if (s.x != 4 || s.y != 6) { return 8; }
    if (!(a == a)) { return 9; }
    if (a == q) { return 10; }
    Box<int32_t> bx = box_give(5);
    if (box_take(bx) != 5) { return 11; }
    Other<int32_t> o; o.v = 7;
    if (other_take(o) != 7) { return 12; }
    Wrap<Box<int32_t>> w; w.inner.v = 9;
    if (wrap_take(w) != 9) { return 13; }
    return 0;
}
