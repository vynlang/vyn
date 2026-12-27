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
> **Not implemented yet:** automatic C++ header parsing (`import cpp <header>`),
> the `cpp::` virtual namespace, source-level `std::` layout / STL bitcast
> (`S11`), `union`, `const`-overloaded methods and virtual bases. The
> `import cpp` form and the `cpp::` namespace below are the target design, not
> current syntax. See [spec/deferred.md](../../spec/deferred.md) §2.3 for the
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
- **Planned (not in 0.7.2)**: `import cpp <header>;` / `import cpp "file.hpp";`
  would parse headers automatically and expose their declarations in the
  `cpp::` namespace. Until then, declarations are copied into the `.vyn`
  file as above; no C shim or hand-written thunk is required.

---

### 2. Zero-Cost Binary Compatibility

Vyn uses one ABI per target, matching the host C++ toolchain:

| Target | ABI | `int64_t` mangled as | Vtable / RTTI |
|---|---|---|---|
| Win64 (`--target msvc`, default) | MSVC x64 | `_J` | Complete/Object locators, `??_R*`, `??_7` |
| Linux x64 (`--platform linux-x64`) | Itanium x64 | `l` | `_ZTV`/`_ZTS`/`_ZTI`, `_ZThn` thunks |

- **Primitive types** match C/C++ sizes and alignments on each target
  ([spec/types.md](../../spec/types.md) §2.1).
- **Plain structs** (no virtual functions, no `#pragma pack`) have the same
  byte layout as the equivalent C++ `struct`.
- **Polymorphic classes**: Vyn emits the platform vtable and RTTI records, so
  `typeid` and virtual dispatch from C++ work on Vyn objects (and Vyn calls
  through C++ vtables).
- **No auxiliary C++ compiler is invoked by Vyn.** The user compiles the C++
  source with `clang++`, `g++` or `cl.exe` and links the objects with the
  Vyn object (see the fixture script for the exact commands).

---

### 3. The `cpp::` Virtual Namespace (planned)

With header parsing (`import cpp`, not yet implemented), imported C++ symbols
would live in a `cpp::` namespace so that C++ functions and types are called as
`cpp::name(...)`. In 0.7.2 the declarations are written directly (section 1),
so no prefix is needed.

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
