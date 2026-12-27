# vyn::span\<T\>

View (borrow) vào một vùng liên tiếp của mảng hoặc vector — **không sở hữu dữ liệu**, bounds-checked, an toàn.

```vyn
import vyn.span;
```

---

### 1. Tại sao cần `span`?

Khi truyền mảng/vector vào hàm, thường không cần ownership — chỉ cần **đọc** (hoặc **sửa**) một phần:

```vyn
// ❌ Copy toàn bộ vector — lãng phí
void printAll(vyn::vector<int32> data) { ... }

// ✅ Borrow qua span — zero-copy
void printAll(vyn::span<int32> data) { ... }
```

---

### 2. Tạo span

```vyn
import vyn.span;
import vyn.vector;

// Từ vector
vyn::vector<int32> v = {10, 20, 30, 40, 50};
vyn::span<int32> all = v.slice();          // [10, 20, 30, 40, 50]
vyn::span<int32> mid = v.slice(1, 4);      // [20, 30, 40]

// Từ fixed-size array
int32[5] arr = {1, 2, 3, 4, 5};
vyn::span<int32> s = arr;                  // Implicit conversion
vyn::span<int32> part = arr.slice(0, 3);   // [1, 2, 3]
```

---

### 3. Truy cập phần tử

```vyn
vyn::span<int32> s = v.slice();

int32 a = s[0];       // Bounds-checked, panic nếu out-of-range (T&)
s[1] = 7;             // ghi qua T&
const vyn::span<int32>& cs = s;
const int32& c = cs[0]; // const T& — overload const của operator[] (O5-D3)
uint64 len = s.len(); // Số phần tử
```

> **O5:** `operator[]` trả `T&`, bản `const` trả `const T&` (O5-D3 overload
> cùng tên). Các method `front`/`back`/`empty`/`slice`/`contains`/`iter`/
> `mut_slice` trong tài liệu cũ chưa có trong `std/span.vyn` (code hiện có
> `len`, `operator[]`, `subslice(start, end)`).

---

### 4. Sub-span (subslice)

```vyn
vyn::span<int32> full = v.slice();         // [10, 20, 30, 40, 50]
vyn::span<int32> sub = full.slice(1, 3);   // [20, 30]
vyn::span<int32> tail = full.slice(3);     // [40, 50] (từ index 3 đến hết)
```

---

### 5. Tất cả methods

| Method | Signature | Mô tả |
|--------|-----------|-------|
| `len()` | `uint64 len()` | Số phần tử |
| `operator[]` | `T& operator[](uint64 i)` | Truy cập/ghi bounds-checked |
| `operator[]` const | `const T& operator[](uint64 i) const` | Truy cập read-only bounds-checked (O5-D3) |
| `subslice(start, end)` | `span<T> subslice(uint64 start, uint64 end)` | Sub-slice `[start, end)` |

> Các method `empty`/`front`/`back`/`slice`/`contains`/`iter` trong tài liệu cũ
> chưa có trong code.

---

### 6. Mutable span

```vyn
// Mutable borrow — có thể sửa phần tử
vyn::vector<int32> v = {1, 2, 3};
vyn::mut_span<int32> ms = v.mutSlice();

ms[0] = 100;  // v[0] giờ = 100

// Aliasing XOR Mutability: không thể có span + mut_span cùng lúc
// vyn::span<int32> s = v.slice(); // ❌ Error: already mutably borrowed
```

---

### 7. Borrowing rules

`span<T>` là **borrow** — phải tuân thủ borrow checker:

```vyn
vyn::vector<int32> v = {1, 2, 3};
vyn::span<int32> s = v.slice();  // Immutable borrow

// v.push(4); // ❌ Error: cannot mutate vector while borrowed by span
io::println(s[0]); // ✅ OK

// s hết scope → borrow giải phóng
v.push(4); // ✅ OK — không còn borrow
```

---

### 8. Dùng trong hàm

```vyn
// Nhận span — không copy, không ownership
int32 sum(vyn::span<int32> data) {
    int32 total = 0;
    for (const int32& n : data) {
        total += n;
    }
    return total;
}

vyn::vector<int32> v = {1, 2, 3, 4, 5};
int32 s = sum(v.slice());       // 15
int32 s2 = sum(v.slice(0, 3));  // 6
```

---

### 9. Layout (nội bộ)

```
┌─────────────────────────────────┐
│  span<T>                       │
│  ┌──────────┐  ┌─────────────┐  │
│  │  ptr      │  │  length     │  │
│  │ (T*)     │  │  (size)     │  │
│  └──────────┘  └─────────────┘  │
└─────────────────────────────────┘
Size = sizeof(pointer) + sizeof(size)  (16 bytes trên 64-bit)
```

Span **không** sở hữu data — chỉ giữ pointer + length. Nhẹ, copy giá rẻ (copy pointer + size, không copy data).

---

### 10. So sánh với các ngôn ngữ khác

| Vyn | Rust | C++ | Go |
|-----|------|-----|----|
| `vyn::span<T>` | `&[T]` | `std::span<T>` (C++20) | `[]T` |
| `vyn::mut_span<T>` | `&mut [T]` | `std::span<T>` (non-const) | `[]T` |
| `s[i]` (bounds-checked) | `s[i]` (panic) | `s[i]` (UB) | `s[i]` (panic) |
| `s.slice(a, b)` | `&s[a..b]` | `s.subspan(a, b-a)` | `s[a:b]` |
