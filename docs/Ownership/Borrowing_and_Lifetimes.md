# 🔍 Borrowing & Lifetimes

Borrowing allows referencing data without transferring ownership. Vyn enforces the **Aliasing XOR Mutability** rule at compile-time to eliminate data races and dangling pointer bugs.

---

### 1. Borrowing Semantics

#### Immutable Borrow (`const T&`)
Multiple immutable references can coexist simultaneously for read-only access:

```vyn
int32 a = 42;
const int32& r1 = a; // Immutable borrow
const int32& r2 = a; // Multiple immutable borrows allowed

// r1 = 50;          // ❌ Error: read-only reference
```

#### Mutable Borrow (`T&`)
Only **one** active mutable reference is permitted at any given time:

```vyn
int32 a = 42;
int32& r = a;        // Mutable borrow

// const int32& r2 = a; // ❌ Error: cannot borrow immutably while mutably borrowed
// int32& r3 = a;       // ❌ Error: only one mutable borrow allowed
```

---

### 2. Aliasing XOR Mutability Rule

```
┌─────────────────────────────────────────────────────────┐
│        Either many read-only references (const T&)      │
│                         - OR -                          │
│           Exactly one mutable reference (T&)            │
└─────────────────────────────────────────────────────────┘
```

The Vyn Borrow Checker analyzes reference usage to ensure references never outlive the data they point to and that mutable references maintain exclusive access.

---

### 3. Lifetime Syntax (`lifetime<...>`)

Vyn uses native generic lifetime parameters declared with `lifetime<$...>` to express reference lifetimes across function boundaries.

#### Syntax Rules:
1. **Lifetime Variables:** Prefixed with `$` (e.g., `$a`, `$b`).
2. **Placement:** Lifetime annotations are placed **between the type and the variable/function name**:
   - `const int32& $a x` (reference to `int32` with lifetime `$a`).
   - Note: `&` is not part of the lifetime syntax; it retains standard C++ alias/reference semantics.
3. **Declaration Ordering:** **Lifetime parameters MUST be declared before template parameters**.

#### Function Lifetimes Example:

```vyn
lifetime<$a, $b>
const int32& $a foo(
    const int32& $a x,
    const int32& $b y
) {
    return x; // ✅ OK: lifetime $a satisfies return lifetime $a
    // return y; // ❌ Error: lifetime $b cannot satisfy return lifetime $a
}
```

#### Lifetime with Templates:

```vyn
lifetime<$a>
template<typename T>
const T& $a selectValue(const T& $a x, const T& $a y) {
    return x;
}
```

---

### 4. NLL-lite — borrow ends at last use (O5)

A declared reference variable (`int32& r = x;` / `const int32& r = x;`) is
released right after the last statement in the same statement list (function
body, compound block, switch case) that mentions it, not only at scope exit:

```vyn
int32 x = 0;
int32& r = x;
r = 2;              // last use of r → released after this statement
int32& s = x;       // ✅ OK: the mutable borrow of x ended
s = 3;
```

```vyn
int32 x = 0;
int32& r = x;
int32& s = x;       // ❌ Error: r is never used again, so it has no last use
                    //    and stays live to scope end
```

The analysis is deliberately conservative:

- Only **declared** reference variables are released early, and only when the
  last use comes **after** the declaration statement (`last_use > decl_stmt`).
  A reference that is never used again keeps the old behaviour and stays live
  to scope exit.
- The scan stays inside one statement list and does not look through function
  calls, field/element access, casts or `delete`; such uses are treated as
  "unknown", which keeps borrows live longer (never shorter).
- Parameters and chains through methods are not early-released.

### 5. Implicit reborrow (O5)

Binding a new reference from a live reference variable, or from a call that
returns `T&` / `const T&`, is a **reborrow** rather than a second independent
borrow:

```vyn
void set(int32& p) { p = 2; }

int32 x = 0;
int32& r = x;       // original borrow (trace mutable_depth = 1)
set(r);             // parameter int32& p reborrows r (graph child, depth = 2), released on return
int32& s = r;       // reborrow of r (child of r's borrow node)
```

Accessors returning references work the same way:

```vyn
struct Box {
    int32 v;
    int32& get() { return this.v; }
    const int32& get() const { return this.v; }
}

Box b;
b.get() = 3;                // write through the mutable reference
int32& a = b.get();         // reborrow of b
const Box& cb = b;
const int32& c = cb.get();  // const receiver selects the const overload
```

Methods may be overloaded on a trailing `const` (O5-D3): `this` carries a const
flag, a `const` receiver only binds to a `const` method, and a mutable receiver
prefers the non-const overload. Writing a field through `this` in a `const`
method is rejected (`cannot assign to const variable`). A method returning
`const T&` can `return this.get();`: the result lifetime is taken from the
receiver. `std/` uses same-name overloads (`get`, `operator*`, `operator[]`)
for the `T&` and `const T&` forms.

Limitations of this subset (documented, not hidden):

- `&expr` (address-of) is only supported on variables in this subset; taking
  the address of an accessor call is a clean compile error, not a crash.

### 6. Borrow graph and nested scopes (I9)

Each granted borrow is a node in a borrow graph (root variable, mutability,
parent reborrow node, borrow-scope depth, live flag), linked to its active
reference. The `mutable_depth` / `shared_count` values shown by
`--audit-unsafe` are derived from the live nodes; they are no longer the
checker's state.

- **Nested mutable borrows are accepted when they are truly nested**: an
  independent mutable borrow in a nested block is allowed while the enclosing
  borrow is suspended, and the outer reference is live again after the block.
  Two mutable borrows in the *same* scope, or a second mutable binding reached
  by a call returning a reference to a plain variable, are still rejected.
- **Reborrows form a chain**: reborrowing through a live mutable reference is
  allowed when every live mutable borrow is the parent or an ancestor of it.
  Sibling reborrows (`int32& b = a; int32& c = a;`) are rejected.
- **Shared and mutable borrows still conflict** on the same variable in every
  scope, including across nested blocks.

For how these rules apply to inheritance, `this`, virtual dispatch and casts, see [OOP_Safety.md](OOP_Safety.md).
