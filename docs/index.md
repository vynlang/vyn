# Vyn Documentation

Vyn is a C++ successor with Rust-style ownership, borrowing and lifetime
checking. This documentation site is built directly from the `docs/` directory
of the [vynlang/vyn](https://github.com/vynlang/vyn) repository.

## Start here

- [Hello World](Getting_Started/Hello_World.md) — build and run your first Vyn program.
- [Basic Types](Language_Fundamentals/Basic_Types.md) — the primitive types and literals.
- [Structs & Classes](Language_Fundamentals/Structs_and_Classes.md) — constructors, destructors, inheritance and virtual dispatch.

## Ownership & safety

- **[OOP Safety](Ownership/OOP_Safety.md)** — owned values vs borrows, `this`, upcasts, virtual dispatch, downcasts, and how `unsafe` / `unverified` affect OOP code.
- [Ownership Model](Ownership/Ownership_Model.md) — one owner, RAII, copy and move semantics.
- [Borrowing & Lifetimes](Ownership/Borrowing_and_Lifetimes.md) — aliasing XOR mutability, NLL-lite, reborrow and the borrow graph.
- [Unsafe vs Unverified](Ownership/Unsafe_vs_Unverified.md) — the capability model (`A`, `B1`, `B2`, `C1`, `C2`).
- [Unsafe & Casts](Ownership/Unsafe_and_Casts.md) — raw operations and cast operators.
- [Null & Error Handling](Ownership/Null_and_Error_Handling.md) — nullability and error values.

## Language

- [Language Fundamentals](Language_Fundamentals/Basic_Types.md) — types, variables, functions, statements, modules, naming, enums/namespaces, structs/classes.
- [Generic Programming](Generic_Programming/Templates_and_Concepts.md) — templates, concepts, compile-time evaluation, macros, operator overloading.

## Standard modules

- [Alloc](Standard_Modules/Alloc.md) · [Arena](Standard_Modules/Arena.md) · [Expected](Standard_Modules/Expected.md) · [HashMap & HashSet](Standard_Modules/HashMap_HashSet.md) · [IO](Standard_Modules/IO.md) · [Math](Standard_Modules/Math.md) · [Optional](Standard_Modules/Optional.md) · [Span](Standard_Modules/Span.md) · [String](Standard_Modules/String.md) · [UniquePtr](Standard_Modules/UniquePtr.md) · [Vector](Standard_Modules/Vector.md)

## Interoperability & reference

- [C Interoperability](Interoperability/C_Interoperability.md) — `import c` and `extern "C"`.
- [C++ Interoperability](Interoperability/Cpp_Interoperability.md) — C++ ABI, `extern "C++"`, vtables, RTTI and the current `import cpp` scope.
- [Benchmarks](BENCHMARKS.md) — measured performance and build/link costs.

> This site is documentation only. Source, release notes and the compiler live
> at [github.com/vynlang/vyn](https://github.com/vynlang/vyn).
