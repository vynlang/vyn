# 🛡️ OOP Safety: Ownership, `this`, Upcasts and Downcasts

Vyn's object-oriented features are built on the same ownership and borrow rules
as the rest of the language. `struct` inheritance, `virtual` methods and casts
do **not** create a second, weaker safety model. This page is the single
reference for how OOP behaves under those rules; the individual rules are
defined in [Ownership_Model.md](Ownership_Model.md),
[Borrowing_and_Lifetimes.md](Borrowing_and_Lifetimes.md) and
[Unsafe_vs_Unverified.md](Unsafe_vs_Unverified.md).

> **Applies to 0.7.5.** The examples and diagnostics below are taken from the
> compiler and its pinned fixtures (for example
> `selfhost/corpus/hir/type/61_inherit_upcast.vyn`,
> `e_36_inherit_upcast_value.vyn`, `e_45_inherit_upcast_indirect.vyn`,
> `selfhost/z2/z29_this_borrow_err.vyn` and
> `selfhost/corpus/mir/lifetime/o5d3_const_overload.vyn`). The page itself
> changed no compiler behaviour.

---

## 1. The short version

| Question | Answer in Vyn |
| :--- | :--- |
| Who owns a `Derived` object? | The variable, field or storage that contains it. An object has one owner at a time. |
| What is a `Base&`, `Derived&` or `const T&`? | A **view** (a borrow) of an object owned somewhere else. It never owns or destroys the object. |
| Does `Derived&` → `Base&` move the object? | No. It only changes which part of the object you can see; ownership stays with the original owner. |
| What is `this`? | A borrow of the receiver: mutable in a normal method, immutable in a `const` method. |
| Does virtual dispatch change lifetime or ownership? | No. It only selects which override runs; the receiver is borrowed for the call exactly as in a direct call. |
| Can I downcast safely? | There is no `as` / `is` and no `dynamic_cast` / `typeid` in the language. `static_cast` between related class pointers is compile-time only and performs **no** runtime check. |
| Does `unsafe` turn off borrow checking for OOP? | No. `unsafe` grants raw operations only. |
| Does `unverified` grant raw operations? | No. It suppresses borrow/lifetime **messages** (`B1`); use `unsafe` for raw pointers and casts. |

---

## 2. Values are owned; references are views

Vyn follows C++ storage and RAII semantics. A local variable, a field or a
heap allocation owns its object; the owner's scope determines the destructor
call. A reference is a borrowed view of that storage.

```vyn
struct Shape {
    int32 id;
    virtual int32 area() const { return 0; }
    virtual ~Shape() {}
};

struct Square : public Shape {
    int32 side;

    Square(int32 s) : side(s) {}

    int32 area() const override {
        return this.side * this.side;
    }
};

int32 read_area(Shape& shape) {
    return shape.area();
}

int32 main() {
    Square sq = {4};       // `sq` owns the Square object
    Shape& shape = sq;     // `shape` is a borrow/view of `sq`; `sq` still owns it
    int32 a = read_area(sq); // `read_area` borrows the object for the call
    return a;
} // ~Square() runs here because `sq` is the owner
```

Consequences:

- Copying a value copies the object (C++ copy semantics, see
  [Ownership_Model.md](Ownership_Model.md)). Polymorphism therefore works
  through references and pointers, not through copied base values.
- A reference parameter does not take ownership and does not invoke the
  destructor. A by-value parameter creates a separate value with its own
  lifetime.
- A reference cannot be used after the owned storage it views has ended;
  the borrow checker reports dangling returns and lifetime violations
  (see [Borrowing_and_Lifetimes.md](Borrowing_and_Lifetimes.md)).

### Value upcast is rejected: no slicing

```vyn
struct Base {
    int32 a;
};

struct Derived : public Base {
    int32 b;
};

void f() {
    Derived d;
    Base b = d; // error: cannot initialize variable 'b' of type 'Base' with a value of type 'Derived'
}
```

`Base b = d;` would copy only the `Base` part and slice off `b`. Vyn rejects
it at compile time instead of silently slicing. Bind a reference or pointer
when you want polymorphism:

```vyn
void g(Derived& d) {
    Base& b = d;   // OK: a view of the same object, still owned by the caller
}
```

---

## 3. Upcasts: direct base, view only

An implicit upcast binds a derived reference to a **direct** base reference:

```vyn
struct Base {
    int32 a;
};

struct Derived : public Base {
    int32 b;
};

void take(Base& r) {
    int32 a = r.a;
}

void use() {
    Derived d;
    take(d);          // OK: Derived directly inherits Base
    Base& base = d;   // OK: view conversion, owner is still `d`
}
```

The conversion does not transfer ownership and does not create a new object.
`base` is a borrow of `d`; the borrow checker treats it as an alias of `d`
for aliasing and lifetime purposes.

Two limits are enforced today:

1. **Only a direct base is implicit.** A chain such as
   `Derived : Middle : Base` requires one view step at a time:

   ```vyn
   struct Base { int32 a; };
   struct Middle : public Base { int32 b; };
   struct Derived : public Middle { int32 c; };

   void g(Base& r) { int32 a = r.a; }

   void f() {
       Derived d;
       // g(d);                    // error: argument 1 of 'g' expects 'Base', got 'Derived'
       Middle& middle = d;         // OK: direct base
       g(middle);                  // OK: direct base of Middle
       Base& base = middle;        // OK: view of a view
   }
   ```

2. **A derived value does not convert to a base value.** Binding a non-const
   `Base&` to a temporary derived value would be a dangling/temporary
   problem, and copying would slice. Keep an owner alive and borrow from it.

Multiple direct bases work the same way; each base reference is its own view
of the object. The pinned fixtures `61_inherit_upcast.vyn` and
`239_inherit_multiple.vyn` cover the positive cases, and
`e_45_inherit_upcast_indirect.vyn` covers the indirect-upcast diagnostic.

---

## 4. `this` is a borrow

A member function does not own the receiver. The compiler passes `this` as a
borrow of the object the method was called on:

- a **non-`const` method** borrows `this` **mutably**;
- a **`const` method** borrows `this` **immutably**;
- the receiver's lifetime covers the call, and a reference returned from the
  method is tied to the receiver's lifetime.

```vyn
struct Box {
    int32 v;

    int32& get() { return this.v; }
    const int32& get() const { return this.v; }

    int32& forward() { return this.get(); }
    const int32& read() const { return this.get(); }

    const int32& bad() const {
        this.v = 9;       // error: cannot assign to const variable
        return this.v;
    }
};

void use() {
    Box b;
    b.v = 3;

    int32& r = b.get();       // mutable receiver -> non-const overload
    r = 4;                    // OK: borrow still live

    const Box& cb = b;        // immutable view of `b`
    const int32& c = cb.get(); // const receiver -> const overload
    const int32& d = cb.read(); // `return this.get();` keeps the receiver lifetime
}
```

### The receiver is a place, not a free alias

Because `this` is a borrow of a place, ordinary aliasing rules apply to it.
Family of errors from `selfhost/z2/z29_this_borrow_err.vyn`:

```vyn
struct S {
    int32 x;

    void m(int32& o) {
        this.x = 1;
        o = 2;
    }

    void f() {
        int32& a = this.x;
        int32& b = this.x;   // error: cannot create a second mutable reference to 'this' — only one mutable borrow at a time
        this.x = 99;         // error: cannot assign to 'this' — it is mutably borrowed
        this.m(a);           // error: cannot pass 'this' by mutable reference — it is already borrowed mutably
        a = 1;
        b = 2;
    }

    void g() {
        S& r1 = this;
        S& r2 = this;        // error: cannot create a second mutable reference to 'this' — only one mutable borrow at a time
        r1.x = 1;
        r2.x = 2;
    }
};
```

Passing the receiver and one of its own places to the same call is also
rejected even when both arguments are written separately:

```vyn
struct P {
    int32 x;

    void m(int32& a) {
        this.x = 1;
        a = 2;
    }

    void bad_method() {
        this.m(this.x); // error: cannot pass 'this' as multiple references when at least one is mutable
    }
};
```

How to fix these:

- Keep **one** live mutable borrow; take `const int32&` when you only read.
- Use separate scopes, or let NLL-lite end a borrow at its last use, before
  creating the next borrow (see [Borrowing_and_Lifetimes.md](Borrowing_and_Lifetimes.md)
  §4–§6).
- Do not store `this` (or a reference to `this.x`) in a longer-lived variable
  unless the receiver outlives that variable; the checker treats `this` as a
  separate origin and will reject a second live mutable view.
- Do not pass `this` and `this.x` to one call that needs mutable access to
  both. Pass distinct places, or pass the value `this.x` by value when the
  callee only needs to read it.

A `const` method can read through `this` and return a `const T&`; it cannot
write a field (`cannot assign to const variable`). Make the method non-`const`
only when it really mutates, and prefer `const` methods for read-only
operations so `const` receivers can call them.

### Methods returning references

A method that returns `T&` / `const T&` returns a borrow of the receiver
(or of a parameter), not ownership. Returning a reference to a local is
rejected with:

```
returning a reference to a local variable (dangling reference)
```

The fix is to return by value, or to return a view of storage whose lifetime
outlives the call (a field of the receiver, a parameter with the right
lifetime, or heap storage the caller owns).

---

## 5. Virtual dispatch does not change ownership or lifetime

`virtual` changes **which function body runs** for a call through a base
reference or pointer. It does not change:

- **who owns the object** — the original owner still destroys it; a virtual
  call through a `Base&` does not copy or adopt the `Derived` object;
- **what `this` is** — inside the override, `this` is still a borrow of the
  same object, with the same `const`/non-`const` rules;
- **how long the borrow lives** — the receiver is borrowed for the call, and a
  reference result is tied to the receiver, not extended by dynamic dispatch;
- **what checks run** — borrow checking, lifetime checking and use-after-move
  checks run on the static call and the body of the selected method just as
  they do for non-virtual calls.

```vyn
struct Animal {
    virtual int32 legs() const { return 0; }
    virtual ~Animal() {}
};

struct Dog : public Animal {
    int32 legs() const override { return 4; }
    ~Dog() {}
};

int32 count_legs(Animal& a) {
    // Virtual dispatch selects Dog::legs at run time. The receiver is still a
    // borrow of the caller's Dog; nothing here extends its lifetime.
    return a.legs();
}

int32 main() {
    Dog dog;
    Animal& view = dog;   // upcast: view only
    return count_legs(view); // 4
} // ~Dog() runs here through the virtual destructor
```

A virtual method has the same return-reference rules as any other method:
returning `this.field` as `T&` is a borrow of the receiver, and returning a
reference to a local is still a dangling-reference error. Dynamic dispatch
does not relax the borrow checker, and an indirect call cannot be used to
smuggle a dangling reference past it.

---

## 6. Downcasts, `static_cast`, and why there is no `as` / `is`

Vyn keeps C++-shaped OOP syntax and deliberately does **not** add `as`,
`is`, `dynamic_cast` or `typeid` to the language:

- **No `as` / `is` keywords.** Casting uses the C++-style cast operators.
- **No `dynamic_cast` in the language.** A runtime checked downcast is not
  part of Vyn's source language.
- **No `typeid` / runtime type query in the language.** Vyn still *emits*
  the platform C++ ABI's RTTI records so C++ code can `typeid` and dispatch on
  Vyn polymorphic objects (see [Cpp_Interoperability.md](../Interoperability/Cpp_Interoperability.md)),
  but the Vyn language itself does not expose a runtime type test. Emitting
  ABI records for interop is not the same as having `dynamic_cast` in the
  language.

### What is allowed

| Operation | Where | Checked? |
| :--- | :--- | :--- |
| `Derived&` → `Base&` (direct base) | safe code, implicit | compile time |
| `static_cast<Base*>` / `static_cast<Derived*>` between statically related class pointers | explicit; pointers are raw and therefore already need `unsafe` to obtain/dereference in practice | compile-time relatedness only; **no runtime type check** |
| `reinterpret_cast`, C-style `(T)expr` | only inside `unsafe { ... }` | programmer's responsibility |
| `const_cast` | only inside `unsafe { ... }` | programmer's responsibility |

`static_cast` knows only the static relationship between classes. For
`struct D : PB`, it accepts both `static_cast<PB*>(d)` and
`static_cast<D*>(pb)` (fixture `272_static_cast_base.vyn`); the reverse
direction is a **downcast** with no runtime check. If `pb` actually points to
a `D`, the downcast is fine; if it points to a plain `PB` or another
derived class, dereferencing the result is undefined behaviour. Vyn will not
diagnose it at run time.

### What to use instead

- Call a **virtual function** on the base reference when the derived object
  can answer the question. This keeps the code safe and needs no downcast.
- Keep the concrete type at the point where you created the object, rather
  than erasing it to a base reference and trying to recover it later.
- If you need a checked downcast, put it behind an explicit API whose contract
  you can review (a virtual query, a tag field, or a library helper). Vyn does
  not currently provide a `vyn::dyn_cast` helper; any future helper would be
  a library-level design on top of these rules, not new syntax.

**Why the restriction exists.** A runtime checked downcast requires type
metadata and a hidden runtime test on every attempted conversion. Vyn keeps
the language surface small and C++-shaped, avoids hidden runtime cost in
polymorphic code, and keeps ownership/borrow checking uniform. The ABI RTTI
needed for C++ interop stays an interop detail; it is not a licence to add
unchecked casts in safe Vyn.

---

## 7. What `unsafe` and `unverified` change for OOP

The full capability table is in
[Unsafe_vs_Unverified.md](Unsafe_vs_Unverified.md). For OOP code, the short
version is:

### `unsafe`

`unsafe` grants **raw operations** (capability `A`): raw pointer
dereferencing and arithmetic, taking addresses with `&`, `nullptr`, manual
allocation (`new`/`delete`/`malloc`/`free`), `reinterpret_cast`,
`const_cast` and C-style casts. It does **not** switch off ownership or
borrow checking:

- `this` rules, aliasing rules, lifetime checks and use-after-move checks
  still run inside `unsafe`;
- bounds checks on fixed-size arrays stay on in `unsafe` from 0.7.5 (`I10`);
- a raw pointer can still alias or outlive storage if you construct it badly.
  The checker tracks raw-pointer origins and tries to reject visible aliases
  and dangling references, but raw pointer dereference is an unsafe operation
  by definition.

```vyn
struct S {
    int32 x;
};

void raw(S* p) {
    unsafe {
        int32* raw = reinterpret_cast<int32*>(p); // raw cast is allowed only here
        *raw = 7;                                 // raw write is allowed only here
    }
}
```

`const_cast<Derived*>(this)` or similar remains an `unsafe` operation: if you
remove `const` from a receiver and mutate through the result, or cast a base
pointer to an unrelated type, the safety argument is yours to prove.

### `unverified`

`unverified { ... }` (or the signature form `unverified fn` /
`unverified int32 method(...)` / `unverified` on a constructor, destructor,
operator or virtual method) turns off **borrow/lifetime diagnostic messages**
(`B1`) for its body. It does **not** grant raw operations: `unsafe` is still
required for `&`, raw pointers, dereference, `reinterpret_cast` or
`const_cast`. `B2` borrow bookkeeping, the `C1` move guard and runtime
bounds checks (`C2`) still run.

For OOP this means an `unverified` method can compile body code that would
normally be rejected as an aliasing violation, for example:

```vyn
struct Box {
    int32 v;

    unverified int32 bump(int32 n) {
        int32 x = this.v;
        int32& a = x;
        int32& b = x;       // B1 would reject this in safe code
        this.v = a + b + n;
        return this.v;
    }
};
```

The same message suppression is available with a block inside a safe method:

```vyn
int32 bump2(Box& box, int32 n) {
    unverified {
        int32& a = box.v;   // no B1 message here, but the contract is yours
        return a + n;
    }
}
```

Use `unverified` only when you have an ownership invariant the compiler
cannot express (an arena, an FFI handle, a ref-counted object whose lifetime
you enforce by hand) and write down the invariant in a `// SAFETY:` comment.
If the promise is wrong, the compiler will not stop the program: you can get
a use-after-free or double-free at run time. `unverified` does not change
`const` checking or types, so `this.v = 9` in a `const` method is still
`cannot assign to const variable`.

---

## 8. Common misconceptions (C++ / Java / Rust)

| Background | What you may expect | What Vyn actually does | Why |
| :--- | :--- | :--- | :--- |
| **C++** | `Base b = d;` compiles and slices the object | Rejected: `cannot initialize variable 'b' of type 'Base' with a value of type 'Derived'` | Copying a base value would lose the derived part; Vyn rejects the silent slice. Use `Base&` / `Base*`. |
| **C++** | Any derived-to-base conversion is implicit, including indirect bases | Only a **direct** base binds implicitly; `Derived : Middle : Base` needs `Middle& m = d; Base& b = m;` | Keeps the view conversion explicit per step and gives a clear diagnostic for indirect upcasts. |
| **C++** | `static_cast<Derived*>(basePtr)` is checked by the compiler or standard | Accepted for statically related class pointers with **no runtime check**; it is valid only if the dynamic object really is `Derived` | Vyn has no `dynamic_cast`; `static_cast` is compile-time relatedness only. Dereferencing a wrong downcast is undefined behaviour. |
| **C++** | `unsafe { ... }` is a "trust me" switch that disables the borrow checker | `unsafe` only grants raw operations (`A`); borrow/lifetime checks, `C1` and bounds checks stay on | `unsafe` and `unverified` have separate jobs; use `unverified` for borrow-contract relief and only when you can prove it. |
| **Java** | `this` is an ordinary reference you can store and pass around freely; objects are kept alive by the GC | `this` is a **borrow** with a mutable/immutable flag; storing it or taking two mutable views is rejected like any other alias; objects die deterministically at scope exit (RAII) | No GC and no hidden strong references. A view must not outlive its owner. |
| **Java** | `instanceof` / downcast is a safe, routine operation | No `is`, no `as`, no `dynamic_cast`, no `typeid` in the language | Vyn keeps C++-shaped casts and avoids hidden runtime type tests; model alternatives with virtual methods or an explicit tagged API. |
| **Java** | A method can freely mutate fields even on a read-only view | A `const` method borrows `this` immutably; writing a field is `cannot assign to const variable` | `const` is enforced as an immutable borrow of the receiver, and `const` overloads are selected by the receiver's constness. |
| **Rust** | `&mut self` and an argument could still alias through a reborrow permit | Passing `this` and `this.x` to one call is rejected: `cannot pass 'this' as multiple references when at least one is mutable` | The receiver is a place with its own origin. A field of `this` aliases the same object; reborrowing does not let two mutable paths coexist. |
| **Rust** | `unsafe` is a general escape hatch from the safety model | `unsafe` grants only raw operations; it does not disable move, bounds or borrow checks | Vyn separates raw operations (`unsafe`) from ownership assumptions the checker cannot express (`unverified`). |
| **Rust** | No inheritance / virtual dispatch, or references behave like a borrow checker with no C++ objects | Vyn has single and multiple inheritance, `virtual`/`override` and C++ ABI vtables, with all borrow rules applied to `this` and base views | Vyn keeps C++ ABI compatibility while applying Rust-style ownership and aliasing rules uniformly. |

---

## 9. Compiler errors → cause → fix

The messages below are real diagnostics pinned in the 0.7.5 golden files
(`selfhost/golden/win64/compile/c.txt` and `selfhost/z2/manifest.txt`).
Line numbers vary by source, so only the message text is quoted.

| Diagnostic (exact text) | Cause | Fix |
| :--- | :--- | :--- |
| `cannot initialize variable 'b' of type 'Base' with a value of type 'Derived'` | Trying to copy a derived value into a base value (value upcast / slicing). | Keep the owner and bind a reference: `Base& b = d;`, or pass `d` to a `Base&` parameter. |
| `argument 1 of 'g' expects 'Base', got 'Derived'` | Implicit upcast across more than one inheritance step, or to an unrelated base. | Step through direct bases: `Middle& m = d; g(m);`. |
| `cannot create a second mutable reference to 'this' — only one mutable borrow at a time` | A second mutable borrow of the receiver, e.g. `int32& a = this.x; int32& b = this.x;` or `S& r1 = this; S& r2 = this;`. | Keep one mutable view. Use `const` for the read-only view, end the first borrow before the second (NLL-lite), or use separate scopes. |
| `cannot assign to 'this' — it is mutably borrowed` | Writing the receiver (or its field) while a mutable reference to `this` is still live. | Perform the write through the existing reference, or end the borrow first; reorder so the alias is not live when you write. |
| `cannot pass 'this' by mutable reference — it is already borrowed mutably` | Passing `this` to a function that takes it by mutable reference while the receiver is already mutably borrowed. | Avoid routing the call through the aliasing reference; restructure so only one mutable path is live at the call site. |
| `cannot pass 'this' as multiple references when at least one is mutable` | Passing `this` (or its field) and another place of the same receiver to one call, e.g. `this.m(this.x)` or `g(this.x, this.x)`. | Pass distinct objects/places, pass `this.x` by value when only reading, or change one parameter to `const T&`. |
| `cannot assign to const variable` | Assigning to a `const` variable, or writing a field through `this` in a `const` method. | Remove `const` from the method only if it truly mutates; otherwise return the new value or mutate through a non-`const` receiver. |
| `returning a reference to a local variable (dangling reference)` | Returning `T&` / `const T&` to a local variable, local field or temporary that dies at function exit. | Return by value, or return a reference to the receiver/parameter/heap storage that outlives the call. |
| `cannot bind a temporary value to a non-const reference` | Binding a temporary (rvalue) such as a call result or cast result to a non-`const` `T&`. | Store the value in a named local first, take `const T&`, or change the parameter to by-value. |

---

## 10. Where the rules live

- [Ownership_Model.md](Ownership_Model.md) — one owner, RAII, copy/move, the
  short OOP summary.
- [Borrowing_and_Lifetimes.md](Borrowing_and_Lifetimes.md) — immutable/mutable
  borrows, NLL-lite, reborrow, borrow graph, const overloads.
- [Unsafe_vs_Unverified.md](Unsafe_vs_Unverified.md) — the capability table
  (`A`, `B1`, `B2`, `C1`, `C2`), provenance notes and the
  `unsafe`/`unverified` decision tree.
- [Unsafe_and_Casts.md](Unsafe_and_Casts.md) — cast operators and raw
  operations.
- [Structs_and_Classes.md](../Language_Fundamentals/Structs_and_Classes.md) —
  struct/class syntax, constructors, destructors, inheritance and virtual
  dispatch.
- [Cpp_Interoperability.md](../Interoperability/Cpp_Interoperability.md) —
  C++ ABI, vtable/RTTI records and the current `import cpp` limits.

Normative details and implementation anchors are in `spec/ownership.md`
(§3 borrow/lifetimes, §7 `unsafe`/`unverified`) and `spec/cast.md`.
