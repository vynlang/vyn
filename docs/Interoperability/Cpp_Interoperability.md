# C++ Interoperability

> **Status (0.7.2 / I11).** Vyn links and calls C++ directly through the platform
> C++ ABI on **Win64 (MSVC ABI)** and **Linux x64 (Itanium ABI)**:
>
> - declare C++ entities in an `extern "C++"` block (free functions, member
>   functions, constructors/destructors, structs/classes passed and returned by
>   value); Vyn mangles them with the standard MSVC / Itanium scheme, so they
>   match objects produced by `clang++`, `g++`, `cl` and `link`;
> - C++ can call Vyn's non-`extern` functions, structs by value, class
>   constructors/destructors/members, virtual methods through Vyn's vtables and
>   Vyn's RTTI, with no hand-written thunk or C shim.
>
> **`import cpp` today (0.7.5):** `import cpp "local.hpp";` and
> `import cpp <system-header>;` parse. A local header found in the source
> directory or an `-I` path is compiled into an object with
> `clang++ -x c++ -c` and linked, while a system header is declaration-only.
> The header's **declarations are not parsed**: still declare the functions,
> types and members in `.vyn` (`extern "C++"` as in section 1, or `extern "C"`
> for an `extern "C"` helper). There is **no `cpp::` virtual namespace** yet;
> `cpp::` is target design, not current syntax.
>
> **Still not implemented:** automatic C++ header parsing (declarations
> extracted into Vyn), the `cpp::` virtual namespace, source-level `std::`
> layout / STL bitcast (`S11`), `union`, `const`-overloaded methods and
> virtual bases. See [spec/deferred.md](https://github.com/vynlang/vyn/blob/main/spec/deferred.md) §2.3 for the
> normative status.
>
> The acceptance fixture is `selfhost/abi/i11_binding_vyn.vyn` +
> `i11_binding_cpp.cpp` + `i11_binding_expected.txt`, driven by
> `selfhost/i11_binding.ps1` over four toolchains (Win64 clang++, Win64 MSVC
> `cl.exe` + `link.exe`, Linux clang++, Linux g++).

---

### 1. Binding C++ declarations: `extern "C++"`

Today Vyn binds C++ declarations written explicitly in the `.vyn` source, in an
`extern "C++"` block. No mirror C++ file is needed for the Vyn side; the C++
side simply defines the same entities with the same signatures.

```vyn
struct Pair {
    int64 a;
    int64 b;
};

extern "C++" {
    struct CppPoint {
        int32 x;
        int32 y;
    };
    struct CppCounter {
        int32 n;
        CppCounter(int32 start);
        ~CppCounter();
        int32 bump(int32 by);
        int32 value() const;
    };
    int64 cpp_step(int64 x);
    Pair cpp_pair_add(Pair p, int64 k);
    CppPoint cpp_point_make(int32 x, int32 y);
}
```

- **Mangling** is the platform standard: `?cpp_step@@YA_J_J@Z` and
  `??0CppCounter@@QEAA@H@Z` on Win64; `_Z8cpp_stepl` and
  `_ZN10CppCounterC1Ei` on Linux. Free functions are **not** module-qualified.
- **Structs by value** follow the platform ABI (MSVC: 1/2/4/8-byte aggregates in
  an integer register, larger or non-trivial aggregates via a hidden pointer;
  Itanium: eightbyte classification, `byval`/`sret` for memory class).
- **Classes**: constructors (`C1`/`C2`, `??0`), destructors (`D0`/`D1`/`D2`,
  `??1`), `const` and non-`const` member functions, virtual methods and vtable
  dispatch all use the standard ABI.
- **Existing `extern "C"`** declarations and calls keep working unchanged and
  are still the right choice for C APIs or for a stable plain-C boundary.
- **`import cpp` (present in 0.7.5, still not a declaration parser):**
  `import cpp <header>;` and `import cpp "file.hpp";` are accepted. A local
  header is compiled into an object (`clang++ -x c++ -c`) and linked; a
  system header is declaration-only. The declarations are **not** imported
  into Vyn, so keep writing them in the `.vyn` file as above (or use
  `extern "C"` for an `extern "C"` helper). Automatic header parsing and the
  `cpp::` namespace remain target design.

---

### 2. Zero-Cost Binary Compatibility

Vyn uses one ABI per target, matching the host C++ toolchain:

| Target | ABI | `int64_t` mangled as | Vtable / RTTI |
|---|---|---|---|
| Win64 (`--target msvc`, default) | MSVC x64 | `_J` | Complete/Object locators, `??_R*`, `??_7` |
| Linux x64 (`--platform linux-x64`) | Itanium x64 | `l` | `_ZTV`/`_ZTS`/`_ZTI`, `_ZThn` thunks |

- **Primitive types** match C/C++ sizes and alignments on each target
  ([spec/types.md](https://github.com/vynlang/vyn/blob/main/spec/types.md) §2.1).
- **Plain structs** (no virtual functions, no `#pragma pack`) have the same
  byte layout as the equivalent C++ `struct`.
- **Polymorphic classes**: Vyn emits the platform vtable and RTTI records, so
  `typeid` and virtual dispatch from C++ work on Vyn objects (and Vyn calls
  through C++ vtables).
- **Manual ABI binding needs no auxiliary C++ compiler on the Vyn side.** For
  `extern "C++"` declarations, the user compiles the C++ source with
  `clang++`, `g++` or `cl.exe` and links the objects with the Vyn object (see
  the fixture script for the exact commands). `import cpp "local.hpp"` is the
  exception: the driver compiles the local header itself with
  `clang++ -x c++ -c` before linking (fixture `243_import_cpp.vyn`).

---

### 3. The `cpp::` Virtual Namespace (planned)

There is no `cpp::` virtual namespace in 0.7.5, including for headers named by
`import cpp`: the directive compiles/links a local header object but does not
import declarations. Declarations are written directly (section 1), so no
prefix is needed. A `cpp::` namespace would be part of a future automatic
header-parsing design.

> **Contrast with C headers:** C headers use the C ABI (no name mangling).
> Vyn declares those with `extern "C"`. See
> [C_Interoperability.md](./C_Interoperability.md).

---

### 4. Safety Classification of C++ APIs (planned)

The safety tiers below describe the intended treatment once automatic header
import exists. In 0.7.2 the compiler does **not** classify imported C++
declarations automatically: as with any foreign call, raw pointers and
ownership crossing the boundary stay behind `unsafe { ... }` and remain the
programmer's responsibility.

#### Tier 1: Safe C++ APIs
Encapsulated types, value types and member functions without raw pointer
exposure could be used directly in safe Vyn code.

#### Tier 2: Unsafe / Raw Pointer APIs
C++ APIs that consume or produce raw pointers (`T*`), raw buffers or unchecked
memory addresses require `unsafe { ... }`.

#### Tier 3: Ambiguous Ownership & Lifetimes
C++ functions returning raw pointers without explicit lifetime annotations
would be conservatively treated as unsafe.

---

### 5. Reverse Interoperability: Calling Vyn from C++

Supported in 0.7.2 (I11). Vyn emits the standard C++ symbols and vtable/RTTI
records, so C++ sees a normal C++ module:

```vyn
// host.vyn (no extern "C": mangled with the platform C++ ABI)
uint64 host_step(uint64 x) {
    return x * 3 + 1;
}

struct Pair {
    int64 a;
    int64 b;
};

Pair vyn_pair_add(Pair p, int64 k) {
    Pair r;
    r.a = p.a + k;
    r.b = p.b - k;
    return r;
}

struct VShape {
    int32 x;
    VShape() { this.x = 0; }
    virtual int32 value() { return this.x + 1; }
    virtual int32 extra() { return this.x + 2; }
};
```

```cpp
// mirror declarations on the C++ side; no hand-written thunk
uint64_t host_step(uint64_t x);            // ?host_step@@YA_K_K@Z / _Z9host_stepm
struct Pair { int64_t a; int64_t b; };
Pair vyn_pair_add(Pair p, int64_t k);

struct ShapeMirror {
    int32_t x;
    virtual int32_t value();
    virtual int32_t extra();
};
// typeid(*shape) works through Vyn's RTTI; call through the Vyn vtable
```

Compile and link (Win64 clang++ example; the fixture script covers MSVC and
Linux clang++/g++ too):

```bash
vyn -c host.vyn -o host.obj --target msvc
clang++ -target x86_64-pc-windows-msvc -std=c++17 -c main.cpp -o main.obj
clang++ -target x86_64-pc-windows-msvc -std=c++17 main.obj host.obj rt.obj -o app.exe
```

On Linux:

```bash
vyn --platform linux-x64 -c host.vyn -o host.o
clang++ -std=c++17 -c main.cpp -o main.o
clang++ -no-pie main.o host.o rt.o -lm -o app
```

Vyn's `export module` also works: an exported module's free functions and
polymorphic classes can be imported from another Vyn file and linked against
other objects (exported symbols use the same standard mangling; see
`selfhost/I_NOTES.md`).
