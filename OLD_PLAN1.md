# Kế hoạch phát triển Vyn 0.1 — Ngôn ngữ độc lập

- **Trạng thái**: Active — chuyển đổi từ C++ subset sang ngôn ngữ độc lập
- **Cập nhật**: 2026-09-10
- **Người tạo**: User + AI

---

## Mục tiêu

Vyn 0.1 là phiên bản đầu tiên của Vyn với tư cách là một **ngôn ngữ lập trình
độc lập**, không còn là "safe C++ subset". Tài liệu này kế hoạch hóa việc
chuyển đổi từ trình biên dịch hiện tại (đã hoàn thành Giai đoạn 1–9 của
[OLD_PLAN.md](file:///d:/project/Vyn/ivyc/OLD_PLAN.md)) sang ngôn ngữ Vyn độc
lập được mô tả trong [docs/](file:///d:/project/Vyn/ivyc/docs/) và
[spec/](file:///d:/project/Vyn/ivyc/spec/).

### Tóm tắt thay đổi cốt lõi

| Khía cạnh | Hiện tại (C++ subset) | Vyn 0.1 (độc lập) |
|-----------|----------------------|-------------------|
| **Tên type** | `int32_t`, `uint32_t`, `float32_t`... | `int32`, `uint32`, `float32`... (bỏ suffix `_t`). `_t` variant giờ báo error, dùng `import cpp` cho tương thích C++ |
| **C-style types** | `#pragma vyn cnumber` gate | Giữ — Vyn dùng chung ABI với C, `#pragma` cần cho `extern "C"` và system interop |
| **Unsafe** | `[[vyn::unsafe]] { }` | `unsafe { }` (keyword, không phải attribute) |
| **Move** | `std::move(a)` (chưa triển khai) | `move(a)` (builtin, không cần `std::`) |
| **Lifetime** | `[[vyn::lt(a)]]` (chưa triển khai) | `lifetime<$a>` + `const T& $a x` (syntax native) |
| **Entry point** | `main()` + CRT `_start` | `vyn_main()` + CRT `_start` (không tự viết `_start`) |
| **Import** | `#include <vyn.h>` | `import vyn.io` (module system) |
| **Function syntax** | `int32_t add(...)` | `int32 add(...)` hoặc `fn add(...) -> int32` |
| **Trailing return** | Không có | `fn name(params) -> Type { }` |
| **Switch fallthrough** | `break` enforcement | `nextcase` / `nextcase label;` (C3-inspired) |
| **Null** | `nullptr` (chỉ unsafe) | `nullptr` (chỉ unsafe); safe dùng `vyn::optional<T>` |
| **Error handling** | Không có | `vyn::expected<T, E>` (không try/catch) |

---

## Hiện trạng tổng quan (2026-09-10)

### Trình biên dịch đã hoàn thành (Giai đoạn 1–9)

Xem chi tiết trong [OLD_PLAN.md](file:///d:/project/Vyn/ivyc/OLD_PLAN.md). Tóm tắt:

| Thành phần | Trạng thái | Ghi chú |
|-----------|-----------|---------|
| Lexer | ✅ | Token stream đầy đủ; raw string, char escape, string prefix |
| Preprocessor | ✅ | `#include`, `#define`, conditional, `#pragma`, `#`/`##` |
| Parser | ✅ | AST đầy đủ; template, concept, module, inheritance |
| HIR | ✅ | Type check, name resolution, constexpr folding, template instantiation |
| MIR | ✅ | CFG lowering, lifetime annotation |
| Interpreter | ✅ | VynInterpret v0.2 (MIR-based, `--run`) |
| Codegen | ✅ | LLVM IR emitter; Itanium/MSVC ABI mangling |
| Linking | ✅ | Object file emission + linker invocation |
| Modules | ✅ | `.vym` binary interface, `export module` / `import` |

### Khoảng cách giữa compiler hiện tại và spec Vyn 0.1

Tài liệu trong `docs/` mô tả ngôn ngữ Vyn độc lập. Trình biên dịch hiện tại chưa
triển khai một số cú pháp mới. Dưới đây là bản đồ khoảng cách:

```mermaid
flowchart TD
    subgraph Current["Compiler hiện tại (C++ subset)"]
        A["Type: int32_t, uint32_t..."]
        B["Unsafe: [[vyn::unsafe]]"]
        C["Move: std::move (chưa có)"]
        D["Lifetime: [[vyn::lt]] (chưa có)"]
        E["Main: int main()"]
        F["Include: #include <vyn.h>"]
        G["Switch: break-only"]
    end

    subgraph Target["Vyn 0.1 (độc lập)"]
        A2["Type: int32, uint32..."]
        B2["Unsafe: unsafe { }"]
        C2["Move: move(a)"]
        D2["Lifetime: lifetime<$a>"]
        E2["Main: vyn_main()"]
        F2["Import: import vyn.io"]
        G2["Switch: nextcase"]
    end

    A -->|"Bỏ _t suffix"| A2
    B -->|"Attribute → keyword"| B2
    C -->|"std::move → move"| C2
    D -->|"Attribute → native generic"| D2
    E -->|"CRT → own runtime"| E2
    F -->|"Preprocessor → module"| F2
    G -->|"Thêm nextcase"| G2

    style Current fill:#fff3e0,color:#e65100
    style Target fill:#c8e6c9,color:#1a5e20
```

---

## Lộ trình Vyn 0.1

### Giai đoạn A — Cú pháp ngôn ngữ độc lập (core syntax migration)

Đây là bước đầu tiên: thay đổi cú pháp lexer/parser để nhận diện ngôn ngữ Vyn
mới. Mỗi task có thể làm độc lập, không phá vỡ backward-compat cho đến khi
migration hoàn tất.

| # | Task | Độ khó | Chi tiết triển khai |
|---|------|--------|---------------------|
| A1 ✅| **Đổi tên type bỏ `_t` suffix** | ★★ | Lexer: thêm `int8`/`int16`/`int32`/`int64`/`uint8`/`uint16`/`uint32`/`uint64`/`float16`/`float32`/`float64`/`float128`/`bfloat16`/`int128`/`uint128`/`iptr`/`uptr`/`size` làm keyword. HIR/Codegen: map type mới → LLVM type (giống `_t` cũ). E3: `_t` variant giờ báo error, dùng `import cpp` cho tương thích C++. Theo [Basic_Types.md](file:///d:/project/Vyn/ivyc/docs/Languag_%20Fundamentals/Basic_Types.md) |
| A2 ✅| **`unsafe` keyword block** | ★ | Lexer: thêm `unsafe` làm keyword. Parser: `unsafe { }` → parse như compound statement, set flag `inUnsafeBlock`. Thay thế `[[vyn::unsafe]] { }` (giữ attribute form làm alias tạm thời). HIR: `requireUnsafe()` check cả hai dạng. Theo [Unsafe_and_Casts.md](file:///d:/project/Vyn/ivyc/docs/Ownership/Unsafe_and_Casts.md) |
| A3 ✅| **`fn` keyword + trailing return type** | ★★ | Parser: `fn name(params) -> Type { body }` — new function declaration form. Dùng chung `parseFunction` với flag `isTrailingReturn`. `auto` cho return type vẫn dùng được (deduction). Theo [Functions.md](file:///d:/project/Vyn/ivyc/docs/Languag_%20Fundamentals/Functions.md) |
| A4 ✅| **`move()` builtin** | ★★ | Parser: nhận diện `move(expr)` như builtin function call (không cần `#include`). HIR: `move(a)` → mark `a` as moved-out, kiểm tra use-after-move ở compile-time. MIR: track move state. Theo [Ownership_Model.md](file:///d:/project/Vyn/ivyc/docs/Ownership/Ownership_Model.md) |
| A5 ✅| **`lifetime<$a>` syntax** | ★★★ | Lexer: nhận diện `$identifier` làm lifetime variable token. Parser: `lifetime<$a, $b>` declaration + `const T& $a x` annotation. HIR: lifetime constraint check (return lifetime phải thỏa). MIR: borrow checker (aliasing XOR mutability). Theo [Borrowing_and_Lifetimes.md](file:///d:/project/Vyn/ivyc/docs/Ownership/Borrowing_and_Lifetimes.md) |
| A6 ✅| **`nextcase` statement** | ★★ | Parser: `nextcase;` (unlabeled) + `nextcase LABEL;` (labeled) + `switch LABEL: { }` (labeled switch). MIR: jump to next/target case entry point. RAII: dtor cleanup case-local vars trước khi jump. Theo [Statements.md](file:///d:/project/Vyn/ivyc/docs/Languag_%20Fundamentals/Statements.md) |
| A7 ✅| **`import cpp` directive** | ★★ | Mở rộng module system (9.2): `import cpp <header>` hoặc `import cpp "file"`. Discovery: tìm Clang/GCC/MSVC trên host. Compile C++ header → object, link. Safety tier classification (safe/unsafe/unknown). Theo [Cpp_Interoperability.md](file:///d:/project/Vyn/ivyc/docs/Interoperability/Cpp_Interoperability.md) |

### Giai đoạn B — Ownership & Safety system

Triển khai hệ thống an toàn memory đầy đủ — trái tim của Vyn.

| # | Task | Độ khó | Chi tiết triển khai |
|---|------|--------|---------------------|
| B1 ✅ | **Borrow Checker (aliasing XOR mutability)** | ★★★★ | MIR: track mọi borrow (mutable/immutable) per variable. Rule: nhiều `const T&` OK, chỉ 1 `T&`, không trộn. Error: "cannot borrow mutably while immutably borrowed". Phân tích CFG để xác định borrow scope end. Theo [ownership.md](file:///d:/project/Vyn/ivyc/spec/ownership.md) §3 |
| B2 ✅ | **Lifetime verification** | ★★★★ | Dựa trên A5. MIR: mỗi reference có lifetime tag. Check: reference không outlive data. Function return ref → lifetime phải thỏa. Dangling reference detection. Theo [ownership.md](file:///d:/project/Vyn/ivyc/spec/ownership.md) §3.4 |
| B3 ✅ | **Move semantics + use-after-move check** | ★★★ | Dựa trên A4. MIR: variable state tracking (initialized / moved-out). Read moved-out → compile error. Reassign → re-initialize. `move()` trên rvalue → OK. Theo [ownership.md](file:///d:/project/Vyn/ivyc/spec/ownership.md) §2.4 |
| B4 ✅ | **Null safety enforcement** | ★★ | Safe zone: `nullptr` forbidden, raw pointer forbidden. Dùng `vyn::optional<T>` thay thế. Unsafe: `nullptr` + `nullptr_t` OK. Parser/HIR: cấm `nullptr` literal ngoài `unsafe { }`. Theo [ownership.md](file:///d:/project/Vyn/ivyc/spec/ownership.md) §4 |
| B5 ✅ | **`vyn::expected<T, E>`** | ★★★ | Stdlib type: `struct expected { T value; E error; bool hasValue; }`. Hỗ trợ return value-or-error. Pattern: `if (result.hasValue) { } else { }`. Thay thế try/catch hoàn toàn. Theo [Null_and_Error_Handling.md](file:///d:/project/Vyn/ivyc/docs/Ownership/Null_and_Error_Handling.md) |
| B6 ✅ | **`vyn::optional<T>`** | ★★ | Stdlib type: `struct optional { bool hasValue; T value; }`. `vyn::nullopt` constant. Hỗ trợ `hasValue` check. Thay thế nullable pointer trong safe zone |

### Giai đoạn C — Runtime & linkage (học theo Rust)

Vyn 0.1 **không tự viết lại C Runtime**. Cách tiếp cận giống Rust: dùng CRT có
sẵn của nền tảng, tĩnh hóa khi cần, chỉ tự viết **lớp wrapper** an toàn bên trên.

> **Bài học từ Rust**: Ngay cả Rust — ngôn ngữ an toàn memory nhất — vẫn link
> CRT mặc định (glibc/Linux, ucrt/Windows, libSystem/macOS). Rust chỉ tự triển
> khai khi ở chế độ `#![no_std]` (bare-metal/embedded). Vyn 0.1 là ngôn ngữ
> ứng dụng, không phải OS/firmware → **dùng CRT, không tự viết lại**.

| # | Task | Độ khó | Chi tiết triển khai |
|---|------|--------|---------------------|
| C1 ✅ | **`vyn_main()` entry point** | ★★ | Codegen: `mangleFunction` rename user `main` → `vyn_main`, sinh C `main()` wrapper gọi `vyn_main()`. `void main()` → auto return 0. `int32 main()` → forward exit code. `std/start.vyn` (Zig-style runtime entry spec). Interpreter: gọi `main` trên MIR. **Không** tự emit `_start` (giao cho CRT) |
| C2 ✅ | **Memory allocator dùng libc** | ★★ | `libvynrt` dùng `malloc`/`free` của libc bên trong, nhưng ** expose Vyn-safe API** (`__vyn_alloc`/`__vyn_free`). Arena layer (bump alloc) phía trên cho temporary. Không reimplement `malloc` — chỉ wrap. Tương tự `std::alloc::System` của Rust. Codegen: `new`→`@__vyn_alloc`, `delete`→`@__vyn_free`, emit inline IR wrappers (null-safe free). Interpreter: `__vyn_alloc`/`__vyn_free` builtins (malloc/free alias). `lib/vynrt.h` + `std/alloc.vyn` |
| C3 ✅ | **io::print()`/`format()` type-safe** | ★★ | `io::print()` / `io::println()` — type-aware wrapper. Dùng `write` syscall (POSIX) hoặc `WriteFile` (Windows) bên dưới, **không** dùng `printf` trực tiếp. Format string `{}` placeholder. Interpreter: built-in. Tự viết format logic (an toàn), chỉ ủy thác I/O raw cho OS/CRT. Triển khai đầy đủ theo `docs/Standard_Modules/IO.md` |
| C4 ✅ | **Static CRT linking (tùy chọn)** | ★★ | CLI flag `--crt-static`: link CRT tĩnh (như Rust `crt-static`). Linux: link `libc.a` thay vì `libc.so`. Windows: link `libcmt` thay vì `msvcrt`. Mặc định: dynamic link (như Rust). Target bare-metal sau này: `#![no_std]` tương đương |
| C5 ✅ | **Vyn runtime library (`libvynrt`)** | ★★ | `libvynrt` — precompiled static lib: allocator (wrap libc), print/format, panic, string ops cơ bản. Link mặc định. Viết bằng C (bootstrap) hoặc Vyn (sau self-host). **Dùng libc bên trong, nhưng user code không gọi libc trực tiếp** |

### Giai đoạn D — Standard library

Stdlib viết bằng Vyn, đủ để viết app thực dụng.

| # | Task | Độ khó | Chi tiết triển khai |
|---|------|--------|---------------------|
| D1 ✅ | **`vyn::string`** | ★★★ | Owned string, UTF-8. Methods: `len()`, `empty()`, `append()`, `concat()`, `substr()`, `==`/`!=`. RAII (auto free). Move semantics. Theo OLD_PLAN.md §10.4 |
| D2 ✅ | **`vyn::vector<T>`** | ★★★ | Dynamic array. Methods: `push()`, `pop()`, `len()`, `[]` (bounds-checked), `iter()`. RAII. Move semantics. Bounds check inline → `__vyn_panic` nếu out-of-range (skip trong unsafe) |
| D3 ✅ | **`vyn::slice<T>`** | ★★ | View vào array/vector, không own. Bounds-checked. Thay raw pointer + length. `T[N]` array → `slice<T>` khi pass to function |
| D4 ✅ | **`vyn::unique_ptr<T>`** | ★★★ | RAII smart pointer. Move-only (không copy). `*` deref (chỉ unsafe hoặc qua safe accessor). Auto free tại scope-exit. Dựa trên B3 move semantics |
| D5 ✅ | **`vyn::hash_map<K,V>` / `vyn::hash_set<T>`** | ★★★ | Hash table. `[]` access, `insert()`, `contains()`, `remove()`. Iterator support. Linear probing hoặc robin hood |
| D6 ✅ | **`vyn::io` module** | ★★ | `io::print()`, `io::println()`, `io::eprint()`, `io::read_line()`. Stdout/stderr/stdin. File I/O: `io::File`, `io::read_file()`, `io::write_file()` |
| D7 ✅ | **`vyn::math` module** | ★ | Math functions: `abs()`, `min()`, `max()`, `sqrt()`, `sin()`, `cos()`, `pow()`, `floor()`, `ceil()`. Constexpr-friendly |

### Giai đoạn E — Loại bỏ C++ legacy

Sau khi stdlib đủ, loại bỏ các C++ legacy features.

| # | Task | Độ khó | Chi tiết triển khai |
|---|------|--------|---------------------|
| E2 ✅ | **Loại bỏ `[[vyn::unsafe]]` attribute** | ★ | Sau A2 ổn định: xóa attribute form, chỉ giữ `unsafe { }` keyword. Error nếu gặp `[[vyn::unsafe]]` |
| E3 ✅ | **Loại bỏ `_t` suffix type** | ★ | Sau A1 migration: xóa `int32_t`/`uint32_t`/etc. Chỉ giữ `int32`/`uint32`/etc. Error nếu gặp `_t` variant. `import cpp` vẫn cho phép `cpp::std::int32_t` cho tương thích C++ |
| E4 ✅ | **Preprocessor → module-only** | ★★★ | Vyn code: chỉ dùng `import`, không `#include`. Preprocessor chỉ cho FFI/macro trong `unsafe`. `#include` cấm trong `.vyn` file (chỉ `.cpp` legacy). Theo OLD_PLAN.md §10.3 |
| E5 ✅ | **Loại bỏ `.cpp` extension support** | ★ | CLI: chỉ nhận `.vyn`. `.cpp`/`.cc`/`.cxx`/`.c` → error "use .vyn extension". (`vyn migrate file.cpp` auto-convert — task G4, chưa làm) |

### Giai đoạn F — Self-hosting (track Vyn 0.5)

Mốc cuối: Vyn tự biên dịch chính nó. Binary duy nhất là `vyn`
(Zig-style; công cụ sau này là subcommand, không tách binary mới).

Điều kiện tiên quyết (đã chốt trước khi port):
1. **Đóng băng syntax core** từ giai đoạn E — tới 0.5 chỉ thêm, không đổi.
2. **Spec 0.5 draft (F0) trước** — port theo spec, không port theo code C++.
3. **Test suite xanh** — sửa hết test fail tồn đọng (`concept_fail`,
   `designated_init`, `using`, `template_deduction`) để có baseline đối chiếu.
4. **Backend vẫn LLVM** (gọi qua C-API, như Zig) — không viết native backend ở 0.5.

| # | Task | Độ khó | Chi tiết triển khai |
|---|------|--------|---------------------|
| F0 ✅ | **Vyn 0.5 spec draft** | ★★ | `spec/ivy05.md`: syntax grammar (EBNF), type system, ownership/borrow, ABI, versioning. `spec/` gỡ khỏi `.gitignore` (được track). `types.md`/`ownership.md` update 0.5. `__vyn__ = 202604L` predefined macro + test |
| F1.1 ✅ | **Port lexer sang Vyn** | ★★ | `bootstrap/lexmod.vyn` + `lexdrive.vyn` (module + driver). Xong khi: byte-identical với `vyn --lex` (flag mới: raw lexer dump) trên 102 files. Harness: `bootstrap/difftest.ps1`. Phát hiện & sửa 4 bug compiler trong lúc port: nested `&&`/`\|\|`/`?:` PHI sai (crash backend), precedence `(a == 1 ? b : 3)` parse sai trong parens (xem `test_shortcircuit.vyn`), `alloca` trong loop body leak stack (hoist về entry — mọi biến loop-local crash past ~40K iters), diamond-import duplicate struct (dedupe ODR khi merge module) |
| F1.2 | **Port preprocessor sang Vyn** | ★★ | `preprocessor.cpp/.h` (`#include` legacy, `#define`, conditional, `#if`, macro, `#pragma`). Xong khi: output sau preprocess khớp bản C++ (so qua `-o .i` / `--tokens`), gồm cả error E4 |
| F1.3 | **Port parser sang Vyn** | ★★★★ | `parser.cpp/.h`, `ast.h` (file lớn nhất — ~3300 dòng). Xong khi: `--ast` dump khớp bản C++, gồm cả mọi error case (E2/E3/E4, type errors ở parse-time) |
| F1.4 | **Port HIR sang Vyn** | ★★★★ | `hir/` (type check, name resolution, borrow/lifetime/move check, template instantiation). Xong khi: `--hir` dump + mọi diagnostic khớp bản C++ |
| F1.5 | **Port MIR + interpreter sang Vyn** | ★★★★ | `mir_builder`, `mir.h`, `interpreter` + `interp_*`. Xong khi: `--mir` dump khớp; `--run` outputs khớp trên toàn bộ suite. Tầng này là bootstrap runner (dùng VynInterpret để chạy compiler Vyn ở F2) |
| F1.6 | **Port codegen sang Vyn (qua LLVM C API)** | ★★★ | `codegen.cpp/.h` gọi LLVM qua `import c <llvm-c/...>`, không dùng C++ API (tránh gánh template/STL interop). Xong khi: LLVM IR text khớp bản C++ (trừ dòng header), object link chạy đúng |
| F1.7 | **Port CLI driver + module I/O sang Vyn** | ★★ | `app/main.cpp`, `module_io.cpp` (arg parse, `import` resolve, `.vym` R/W, link orchestration). Xong khi: binary tự host build được chính nó — tiền đề cho F2 |
| F2 | **Bootstrap validation + CI dogfood** | ★★★ | `vyn` biên dịch chính nó. CI chạy compiler do Vyn-built trên toàn bộ test suite — output phải khớp bản C++-built. Đây là định nghĩa "xong" của self-hosting |
| F3 | **Port std/runtime sang Vyn** | ★★★★ | `libvynrt` (allocator, print/format, panic) + std modules viết lại bằng Vyn, bỏ phụ thuộc C++. Backend vẫn LLVM — port compiler (F1) trước, std sau (tránh deadlock: compiler Vyn cần std tối thiểu để viết) |

*Quy tắc sequencing F1: làm tuần tự F1.1 → F1.7 (mỗi tầng phụ thuộc output tầng
trước). Mỗi tầng xong phải pass differential test với bản C++-built trước khi
sang tầng tiếp theo. Theo OLD_PLAN.md §10.5.*

### Giai đoạn G — Tooling (viết bằng Vyn, sau F)

Làm sau self-hosting để không viết 2 lần (C++ rồi port lại). Mọi tool viết
trực tiếp bằng Vyn trên compiler tự host.

| # | Task | Độ khó | Chi tiết triển khai |
|---|------|--------|---------------------|
| G1 | **`vyn fmt` — formatter** | ★★ | Auto-format Vyn code. Style guide: indent 4 spaces, `{` cùng dòng, no trailing whitespace. AST-based (không text-based) |
| G2 | **`vyn doc` — documentation generator** | ★★ | Generate HTML docs từ `///` doc comments. Support `@param`, `@return`, `@example`. Cross-reference |
| G3 | **LSP server** | ★★★ | Language Server Protocol. Features: go-to-definition, hover, autocomplete, diagnostics, rename refactoring. Dùng `vyn` làm backend |
| G4 | **`vyn migrate` — auto-convert** | ★★ | Phần nợ của E5: `.cpp` → `.vyn` tự động. Rewrite đã được định nghĩa sẵn bởi E2/E3/E4: `[[vyn::unsafe]]` → `unsafe { }`, strip `_t` suffix, `#include` → `import`, rename extension |
| G5 | **Diagnostic style riêng** | ★ | Error messages có hint sửa lỗi (gợi ý fix). Color output (terminal ANSI). Error codes (VYN-E001). Consistent format: `error[VYN-E001]: message` |

---

## Thứ tự ưu tiên

```mermaid
flowchart LR
    subgraph P1["Ưu tiên 1 — Core syntax"]
        A1["A1: Đổi tên type"]
        A2["A2: unsafe keyword"]
        A3["A3: fn keyword"]
    end

    subgraph P2["Ưu tiên 2 — Safety system"]
        B1["B1: Borrow checker"]
        B3["B3: Move semantics"]
        B4["B4: Null safety"]
    end

    subgraph P3["Ưu tiên 3 — Runtime (wrap CRT)"]
        C1["C1: vyn_main() entry"]
        C3["C3: vyn::print/format"]
        C5["C5: libvynrt (wrap libc)"]
    end

    subgraph P4["Ưu tiên 4 — Stdlib"]
        D1["D1: vyn::string"]
        D2["D2: vyn::vector"]
        D6["D6: vyn::io"]
    end

    subgraph P5["Ưu tiên 5 — Legacy removal"]
        E2["E2: Bỏ unsafe attr"]
        E3["E3: Bỏ _t suffix"]
        E4["E4: Module-only"]
    end

    subgraph P6["Ưu tiên 6 — Self-host (0.5)"]
        F0["F0: Spec 0.5 draft"]
        F1["F1: Port compiler → Vyn"]
        F3["F3: Port std/runtime → Vyn"]
    end

    subgraph P7["Ưu tiên 7 — Tooling (bằng Vyn)"]
        G1["G1: vyn fmt"]
        G3["G3: LSP server"]
        G4["G4: vyn migrate"]
    end

    P1 --> P2 --> P3 --> P4 --> P5 --> P6 --> P7

    style P1 fill:#c8e6c9,color:#1a5e20
    style P2 fill:#bbdefb,color:#0d47a1
    style P3 fill:#fff3e0,color:#e65100
    style P4 fill:#f3e5f5,color:#7b1fa2
    style P5 fill:#ffcdd2,color:#b71c1c
    style P6 fill:#cfd8dc,color:#263238
    style P7 fill:#d7ccc8,color:#4e342e
```

**Nguyên tắc**: Mỗi task phải có test file trong `examples/`. Mỗi task hoàn
thành → update checklist. Backward-compat maintained cho đến khi giai đoạn E
loại bỏ legacy.

---

## Tiêu chí hoàn thành Vyn 0.1

1. **Cú pháp độc lập**: `int32` (không `int32_t`), `unsafe { }` (không
   `[[vyn::unsafe]]`), `move()` (không `std::move`), `fn` keyword, `lifetime<>`.
2. **Safety system**: Borrow checker (aliasing XOR mutability), lifetime
   verification, use-after-move detection, null safety enforcement.
3. **Runtime (học theo Rust)**: Dùng CRT có sẵn, không tự viết lại. `vyn_main()`
   entry point. `libvynrt` wrap libc (allocator, print/format, panic). Static
   link tùy chọn (`--crt-static`). User code không gọi libc trực tiếp.
4. **Stdlib tối thiểu**: `vyn::string`, `vyn::vector<T>`, `vyn::optional<T>`,
   `vyn::expected<T,E>`, `vyn::io`, `vyn::math` — đủ viết app thực dụng.
5. **Module-only**: Vyn code dùng `import`, không `#include`. Preprocessor chỉ
   cho FFI/macro trong unsafe.

Self-hosting (F) và tooling (G) thuộc Vyn 0.5, không phải 0.1.
Phiên bản 1.0 chỉ đặt khi cam kết ổn định (semver) — 0.x được phép breaking change.

**Quy ước version**: 0.1 = syntax độc lập + compiler C++ + dùng CRT/libc
(hiện tại). 0.5 = compiler tự host + std/runtime bằng Vyn (backend vẫn LLVM).
1.0 (tương lai) = đóng băng đảm bảo ổn định.

**Quy ước tên binary**: một binary duy nhất là `vyn` (Zig-style).
Không còn tên `ivyc`.

---

## Kiến trúc compiler (không đổi)

Pipeline giữ nguyên từ Giai đoạn 1–9:

```
Source (.vyn) → Lexer → Preprocessor → Parser → AST → HIR → MIR → LLVM IR → Native
                                                     ↘ VynInterpret (--run)
```

Thay đổi chỉ ở **nội dung** mỗi tầng (cú pháp mới, safety check mới, runtime
mới), không thay đổi **kiến trúc** pipeline.

### Cấu trúc source code

```
src/
  app/main.cpp          — CLI driver
  parsing/
    lexer.cpp/.h        — token stream
    preprocessor.cpp/.h — #include, #define, conditional
    parser.cpp/.h       — AST builder
    module_io.cpp/.h    — .vym module interface
    token.h             — token kinds
    ast.h               — AST node definitions
  hir/
    hir.h               — HIR types
    hir_builder.cpp/.h  — type check, name resolution, template
  mir/
    mir.h               — MIR types
    mir_builder.cpp/.h  — CFG lowering, lifetime annotation
    interpreter.cpp/.h  — VynInterpret (--run)
    interp_*.h          — interpreter internals
  codegen/
    codegen.cpp/.h      — LLVM IR emitter
  common/
    diagnostic.h        — error/warning system
lib/
  vyn.h                — stdlib header (sẽ thay bằng vyn module)
examples/
  test_*.vyn/.cpp      — test files
```

---

## Liên kết

- [OLD_PLAN.md](file:///d:/project/Vyn/ivyc/OLD_PLAN.md) — kế hoạch cũ (Giai đoạn 1–10)
- [README.md](file:///d:/project/Vyn/ivyc/README.md) — giới thiệu Vyn
- **Spec**:
  - [spec/types.md](file:///d:/project/Vyn/ivyc/spec/types.md) — kiểu số (cần update cho 0.1)
  - [spec/cast.md](file:///d:/project/Vyn/ivyc/spec/cast.md) — cast operators
  - [spec/ownership.md](file:///d:/project/Vyn/ivyc/spec/ownership.md) — ownership & borrow
  - [spec/dropped.md](file:///d:/project/Vyn/ivyc/spec/dropped.md) — cấu trúc bị loại bỏ
- **Docs** (ngôn ngữ độc lập):
  - [docs/Getting_Started/](file:///d:/project/Vyn/ivyc/docs/Getting_Started/) — hello world
  - [docs/Languag_ Fundamentals/](file:///d:/project/Vyn/ivyc/docs/Languag_%20Fundamentals/) — types, variables, functions, statements, structs, enums, modules, naming, comments
  - [docs/Ownership/](file:///d:/project/Vyn/ivyc/docs/Ownership/) — ownership, borrowing, unsafe, null/error
  - [docs/Generic_Programming/](file:///d:/project/Vyn/ivyc/docs/Generic_Programming/) — templates, concepts, compile-time, operators, macros
  - [docs/Interoperability/](file:///d:/project/Vyn/ivyc/docs/Interoperability/) — C++ interop
