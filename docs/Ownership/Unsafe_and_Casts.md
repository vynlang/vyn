# 🛡️ Unsafe & Cast Operators

Vyn enforces memory safety by default. Low-level memory manipulations, raw pointers, manual allocations, and unsafe type coercions are restricted strictly to explicit `unsafe` blocks.

---

### 1. The `unsafe` Block

Any operation outside the safe subset of Vyn must be encapsulated inside `unsafe { ... }`:

```vyn
void rawMemoryExample() {
    unsafe {
        // Raw pointer arithmetic and direct allocation allowed only here
        void* ptr = malloc(1024);
        // ...
        free(ptr);
    }
}
```

#### What is restricted to `unsafe`:
- Raw pointer dereferencing and pointer arithmetic (`ptr + offset`).
- Calling external C functions (`extern "C"` declarations).
- Manual memory management (`malloc`, `free`, `new`, `delete`).
- Type-punning and non-trivial pointer casting (`reinterpret_cast`).
- Bypassing const correctness (`const_cast`).

For what `unsafe` still protects after 0.7.0, when `unverified { }` is the right tool instead,
and the full capability table, see [`unsafe` vs `unverified`](Unsafe_vs_Unverified.md).

---

### 2. Cast Operators

Vyn provides explicit casting mechanisms to handle conversions safely and transparently.

| Cast Operator | Safety Status | Use Case |
| :--- | :--- | :--- |
| `static_cast<T>(expr)` | **Safe (compile-time check)** | Numeric promotions/truncations, enum-to-integer, and statically related class pointer conversions (both directions, no runtime type check). |
| `reinterpret_cast<T>(expr)` | **Unsafe only** | Low-level bit reinterpretation and arbitrary pointer casting. |
| `const_cast<T>(expr)` | **Unsafe only** | Explicit removal/addition of `const` qualifiers. |
| C-style `(T)expr` | **Unsafe only** | Legacy conversions; strictly forbidden in safe code. |

#### Safe Casting (`static_cast`)

```vyn
int32 wholeNumber = 100;
float32 decimalNumber = static_cast<float32>(wholeNumber);

enum class Kind : uint8 { Primary = 1 };
uint8 raw = static_cast<uint8>(Kind::Primary);
```

#### Unsafe Casting (`reinterpret_cast` & `const_cast`)

```vyn
unsafe {
    iptr address = 0xDEADBEEF;
    int32* ptr = reinterpret_cast<int32*>(address);

    const int32 original = 42;
    int32* mutableRef = const_cast<int32*>(&original);
}
```

---

### 3. 🚫 Casts Around OOP Types

`dynamic_cast` and `typeid` are **not part of the Vyn language**: Vyn has no runtime type query or runtime-checked downcast in source. Vyn still emits the platform C++ ABI's RTTI records so C++ code can `typeid` and dispatch on Vyn polymorphic objects (see [Cpp_Interoperability.md](../Interoperability/Cpp_Interoperability.md)); that is an ABI interop detail, not a language feature. `static_cast` between statically related class pointers is compile-time only and performs no runtime check.

For the complete OOP ownership, `this`, upcast, virtual dispatch and cast rules, see [OOP_Safety.md](OOP_Safety.md).
