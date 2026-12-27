# 🔄 C++ Interoperability (`import cpp`)

Vyn provides native, seamless interoperability with C++ libraries and standard headers without requiring manual FFI wrappers, C-shim glue code, or redundant function re-declarations.

---

### 1. The `import cpp` Syntax

Vyn allows direct importation of C++ standard libraries and header files using the `import cpp` directive:

```vyn
// Importing C++ standard library headers
import cpp <vector>;
import cpp <string>;

// Importing local C++ header files
import cpp "graphics/renderer.hpp";
import cpp "legacy_library.h";
```

---

### 2. Zero-Cost Binary Compatibility: Why No FFI Is Needed

> **Trạng thái ABI (0.7.1): CHƯA tương thích C++.** Vyn sinh vtable mang *hình dạng* tên Itanium (`_ZTV<struct>`) nhưng mangle hàm thành viên theo kiểu MSVC, không có RTTI, không có thunk điều chỉnh `this`, và `max_align_t` theo LLVM (16) chứ không theo MSVC (8). Truyền class đa hình hoặc gọi ảo xuyên biên giới Vyn ↔ C++ **hôm nay không hoạt động**. Xem [spec/deferred.md](../../spec/deferred.md) §2.3 — đó là nguồn đúng, mục này chỉ tóm tắt.
>
> Kế hoạch trả nợ [OLYMPIA_PLAN.md](../../OLYMPIA_PLAN.md) (`O0`–`O5`) **không mở ABI**. Tài liệu ánh xạ ABI Vyn ↔ C++ là phạm vi của dự án **Iris**, khoá ở 7.x.

Vyn khởi đầu là một subset an toàn của C++, và **giữ cú pháp C++** (không theo Rust: tham chiếu viết `T&` / `const T&`). Nhưng **cú pháp giống** không phải **ABI giống** — 0.7 mới chỉ đúng ở phần kiểu nguyên thuỷ và `extern "C"`, chưa đúng ở phần vtable/RTTI/mangle.

Phần **đã** đúng ở mức máy:
- **`extern "C"` hoạt động:** khai báo không có thân hàm, không mangle, link trực tiếp với UCRT/LLVM-C — đây là đường FFI duy nhất đang dùng thật trong `selfhost/` (`codegen.vyn`) và `std/rt.vyn`.
- **Kiểu nguyên thuỷ khớp kích thước:** `int8`…`int64`, `float32`/`float64` theo bảng [spec/types.md](../../spec/types.md) §2.1.
- **Struct thuần (không hàm ảo) khớp layout** nếu không có `#pragma pack` — xem giới hạn ở `deferred.md` §2.3.
- **No Redundant Declarations:** Because Vyn uses C++ ABI natively, you do **not** need to re-declare functions from imported C++ headers in your `.vyn` file, and you do **not** need `extern "C"` wrappers. The C++ header's function signatures are directly callable from Vyn code.
- **Auxiliary Compiler Pipeline:** Vyn does not ship with a built-in C++ compiler. When downloading Vyn, users can optionally bundle Clang. If Clang is not bundled, Vyn automatically discovers an existing C++ compiler available on the host machine (e.g. Clang, GCC, MSVC `cl.exe`) to compile C++ source/headers into compatible object files, and the linker directly joins them together seamlessly.

---

### 3. The `cpp::` Virtual Namespace

All symbols imported via `import cpp` are placed into the **`cpp::` virtual namespace**. This means:
- C++ functions and types are accessible via the `cpp::` prefix.
- Không cần `extern "C"` cho **hàm tự do không mang kiểu class**; linker resolve symbol mang kiểu C++ trực tiếp. **Không** áp dụng cho hàm ảo, template specialization, hay class truyền by-value — xem ghi chú ABI ở đầu mục 2.
- No function re-declaration is needed in the `.vyn` file — the header's declarations are used as-is.

```vyn
import cpp "math/geometry.hpp";

void main() {
    // Call C++ function directly via cpp:: namespace
    double area = cpp::circle_area(5.0);

    // Use C++ types directly
    cpp::Point p;
    p.x = 3.0;
    p.y = 4.0;
}
```

> **Contrast with `import c`:** C headers use a different ABI (C calling convention, no name mangling). Because of this ABI mismatch, `import c` **requires** explicit `extern "C"` declarations in the `.vyn` file and does **not** use the `cpp::` namespace. See [C_Interoperability.md](./C_Interoperability.md) for details.

---

### 4. Safety Classification of C++ APIs

Because C++ does not enforce Vyn's compile-time memory safety and lifetime guarantees, Vyn classifies imported C++ APIs into three distinct safety tiers:

---

#### Tier 1: Safe C++ APIs
Encapsulated types, value types, and member functions without raw pointer exposure can be used directly in safe Vyn code.

```vyn
import cpp "geometry/vector.hpp";

void main() {
    // Vector manages its own memory safely via RAII
    cpp::Vector v;
    v.push_back(42); // ✅ Safe: direct execution
}
```
> **Rule:** Originating from C++ does not automatically mean unsafe. High-level, well-encapsulated C++ types remain safe to use in Vyn.

---

#### Tier 2: Unsafe / Raw Pointer APIs
C++ APIs that consume or manipulate raw pointers (`T*`), raw buffers, or unchecked memory addresses require manual verification.

```vyn
// C++ declaration: void write_data(int32* ptr, size n);
import cpp "lowlevel/io.hpp";

void execute(int32* buffer, size length) {
    unsafe {
        // Compiler cannot guarantee pointer validity or bounds
        cpp::write_data(buffer, length);
    }
}
```
> **Rule:** Vyn compiler cannot verify pointer validity across foreign boundaries. All raw pointer invocations must be enclosed within `unsafe { ... }`.

---

#### Tier 3: Ambiguous Ownership & Lifetimes
C++ functions that return raw pointers without explicit lifetime annotations or known ownership semantics are treated as unsafe by default.

```vyn
// C++ declaration: const char* get_name();
import cpp "system/info.hpp";

void retrieveInfo() {
    unsafe {
        // Unknown lifetime: pointer might be static, heap-allocated, or transient
        auto name = cpp::get_name();
    }
}
```

```text
[Importer Declaration Metadata]
cpp::get_name:
    return: const char*
    lifetime: unknown
    safety: unsafe
```

> **Rule:** When lifetime or ownership cannot be formally modeled by Vyn's Borrow Checker, the compiler conservatively flags the API as `unsafe`.

---

### 5. Reverse Interoperability: Calling Vyn from C++

> **Chưa hỗ trợ ở 0.7.0–0.7.1.** Mục này mô tả **đích** của 7.x, không phải trạng thái hiện tại — xem ghi chú ABI ở đầu mục 2.

Khi ABI được khoá ở 7.x, C++ sẽ dùng được module Vyn trực tiếp. Điều đúng **hôm nay**:

1. **Struct thuần khớp layout** với C++ khi không có hàm ảo và không có `#pragma pack`; `Point` của Vyn và `struct Point` của C++ cùng byte layout.
2. **Hàm tự do mangle theo kiểu C++** và linker resolve được; **hàm ảo thì không** — vtable Vyn thiếu RTTI và thunk `this`.
3. **`const T&` / `T&` truyền được** sang C++ với zero-copy, vì cả hai đều là con trỏ ở máy (xem `spec/ownership.md` §3: `T&` ≡ `&mut T`, `const T&` ≡ `&T`).

#### Workflow:

1. **Write Vyn code with `export`:**
   ```vyn
   // math_ops.vyn
   export module math_ops;

   export struct Vector3 {
       float32 x;
       float32 y;
       float32 z;

       float32 lengthSquared() const {
           return this.x * this.x + this.y * this.y + this.z * this.z;
       }
   };

   export int32 compute(int32 a, int32 b) {
       return a * b + 42;
   }
   ```

2. **C++ Header Declaration (`math_ops.hpp`):**
   `vyn` can emit a matching C++ header or you can declare matching signatures directly in C++:
   ```cpp
   // math_ops.hpp
   #pragma once
   #include <cstdint>

   struct Vector3 {
       float x;
       float y;
       float z;

       float lengthSquared() const;
   };

   int32_t compute(int32_t a, int32_t b);
   ```

3. **Include and Call from C++:**
   ```cpp
   // main.cpp
   #include <iostream>
   #include "math_ops.hpp"

   int main() {
       Vector3 v{1.0f, 2.0f, 3.0f};
       std::cout << "Len sq: " << v.lengthSquared() << "\n";
       std::cout << "Compute: " << compute(10, 5) << "\n";
       return 0;
   }
   ```

4. **Compile and Link:**
   ```bash
   vyn -c math_ops.vyn -o math_ops.obj
   clang++ main.cpp math_ops.obj -o app
   ```

