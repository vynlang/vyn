<div align="center">

<img src="assets/icon.svg" alt="Vyn" width="150">

# Vyn Programming Language

**A C++ successor with Rust-style memory safety — familiar syntax, zero-cost performance, and an ABI being redesigned for native C++ interop.**

</div>

---

## What is Vyn?

> ### A note on how this project is built
>
> **The entire Vyn source code was written by an AI agent — specifically
> models in the DeepSeek family.** The compiler, runtime, standard library,
> tooling and tests were all produced this way; no part of the codebase was
> written by hand. Judge the project by what it does: the bootstrap chain
> reproduces byte-identical objects, the golden suite pins 1 198 fixtures
> across 10 modes on Win64 (14 184 checks) and 1 214 fixtures / 14 366 checks on
> Linux, and every known compiler bug is written down in
> [`selfhost/ORACLE_BUGS.md`](selfhost/ORACLE_BUGS.md) as either fixed
> (`fixed`) or deliberately kept (`accepted`) rather than quietly forgotten.
> Concrete findings are welcome and worth more than a verdict on the
> toolchain that produced the code. If you do not agree with this way of
> working, note that [Goose](https://github.com/aardappel/goose) is built the
> same way.
>
> We believe one person working 60+ hours a week with an agent can do better
> than a seasoned team. For a very closely aligned perspective, watch
> [this video by Theo (T3.gg)](https://youtu.be/4I3xRJ5xwtA).

Vyn is a modern systems programming language built on the syntax, features, ABI
and libraries of C++. It is a successor to C++ in the spirit of Carbon: it keeps
the language developers already know instead of asking them to start over.
Around 80–90% of Vyn syntax is taken directly from C++.

If C3 is a modern C, Vyn is a modern C++.

**Why Vyn?**

- **Memory safety on a C++ foundation.** Vyn applies Rust-style ownership,
  borrowing and lifetime checking to C++ semantics — no garbage collector and no
  runtime overhead.
- **Zero-FFI C++ interoperability (source-level binding shipped in 0.7.2).**
  Unlike Rust or Zig, Vyn shares the native C++ ABI (Itanium on Linux, MSVC on
  Windows): declare C++ entities in an `extern "C++"` block and Vyn mangles
  them with the standard MSVC/Itanium scheme, so Vyn and C++ code call each
  other directly — free functions, member functions, constructors/destructors,
  structs by value, vtables and RTTI — with no hand-written thunk or C shim
  (acceptance fixture `selfhost/abi/i11_binding_*` passes on four toolchains:
  Win64 clang++, Win64 MSVC `cl.exe`+`link.exe`, Linux clang++, Linux g++).
  On Windows/MSVC the ABI gates are **87/87** layout/vtable, **13/13** C
  interop and the new two-way I11 binding gate; Linux Itanium/LP64 is gated
  under O6b plus the platform-keyed golden tree at **1 214 fixtures / 14 366
  checks / 0 failures**; see
  [ABI compatibility status](#abi-compatibility-status). Still deferred:
  automatic C++ header parsing (`import cpp`/`cpp::` are target design, not
  syntax yet), the 24-byte `std::vector` layout / STL bitcast (`S11`),
  `union`, `const`-overloaded methods and virtual bases. The mapping and gaps
  are tracked in [`spec/deferred.md` §2.3](spec/deferred.md) and
  **[Iris](https://github.com/vynlang/Iris)**.
- **A familiar language.** Declarations, expressions, operators and much of the
  standard vocabulary come straight from C++, so existing C++ developers are
  productive on day one.

---

## History

Vyn began as a safe subset of C++. Strict C++ backwards compatibility soon
became the limiting factor: ISO/IEEE standardization constraints blocked syntax
modernizations and deeper compile-time safety guarantees. Vyn therefore grew
into an independent language, keeping C++'s ergonomics, interop model and
library model while defining its own specification.

The compiler became fully self-hosted on 22 November 2026: the C++
implementation was retired and `vyn` now builds itself (see
[Self-Hosted Compiler](#self-hosted-compiler-22-november-2026)).

On 29 November 2026 the language was renamed **Vyn** and the project moved to
[vynlang/vyn](https://github.com/vynlang/vyn).  The rename also unified the
toolchain: one `vyn` binary is both the package manager and the compiler (the
package/build commands are subcommands of `vyn`, not a second executable), and
the file extensions became `.vyn` for sources and `.vym` for module interfaces.
Pre-rename `.ivy` sources and `.ivm` interfaces are still accepted while old
trees are in circulation.

---

## Hand-off notice (0.7.2)

**0.7.2 is the current release** and the version the dependent projects build
against:

- **Loki** — **safety research**. The frozen 56-fixture pack was run on 0.7.1:
  56/56 produced a result with no crashes (6 accepted, 50 rejected); see
  [`selfhost/L1_LOKI_RESULTS.md`](selfhost/L1_LOKI_RESULTS.md).
- **Iris** ([vynlang/Iris](https://github.com/vynlang/Iris)) — **ABI** work (the
  Vyn ↔ C++ ABI map). A1/A2/A3/A4/A4b from Iris' report are fixed in 0.7.1;
  0.7.2 adds I11 (standard MSVC/Itanium mangling, `extern "C++"` declarations,
  Win64 aggregate ABI, two-way C++ binding). `std8_layout.py` still needs the
  `slice` → `span` update on the Iris side.

**Both Loki and Iris are allowed to use this version (Vyn 0.7.2).** Build and
test against 0.7.2 and report findings against it.

---

## Where the project is right now

**0.7.2 is shipped and stamped** (`vyn --version` → `0.7.2`, tag `0.7.2`,
2026-12-28). It follows **0.7.1** (tag `0.7.1` = `92cbc01`, 2026-12-27), which
completed `I3b` (MIR move guard C1 inside `unsafe`), `A1` (layout in dependency
order), `A2` (SysV x86-64 struct by-value ABI on Linux), `A3` (base
destructors on Linux), `A4` (`.vym` access markers), `A4b` (`slice<T>` →
`span<T>`), `I4`, `I5` and the Loki run `L1`. 0.7.2 delivers three packages:

- **P1 — optimized codegen:** LLVM `default<O2>` pass pipeline plus C default
  argument promotions for varargs; `native_host` is level with plain C++
  (0.99×), tight cross-language calls dropped from ~187 ms to ~50 ms.
- **I11 — source-level C++ ABI + direct binding:** standard MSVC x64 and
  Itanium mangling (free/member/ctor/dtor, name/type backrefs, access/virtual
  codes, `PEAU`/`PEAV`), `extern "C++"` declarations for C++ free/member
  functions, ctors/dtors, structs/classes/enums/using, Win64 aggregate
  by-value ABI and hidden `sret`, Linux `C1`/`D1` aliases and `D0`
  declarations, `.vym` polymorphism flags; two-way C++ binding fixture
  passes on Win64 clang++/MSVC and Linux clang++/g++ with no hand thunks.
- **X1 — benchmarks:** checked-in `bench/` harness and
  [`docs/BENCHMARKS.md`](docs/BENCHMARKS.md) with measured Win64 numbers for
  Vyn–C++, Rust–C++ (FFI and `cxx`) and Zig–C++ (Linux columns `chưa đo`).

- **Golden:** Win64 **1 198 fixtures / 14 184 checks / 0 failures**; Linux
  **1 214 fixtures / 14 366 checks / 0 failures**.
- **Next:** **0.7.3** is the **Linux x64** release (`Z1`: X1 benchmarks
  measured on GitHub Actions CI/CD for Linux x64 and Win64 rerun, plus Linux
  gates in [PLAN.md](PLAN.md)); after that the
  remaining 0.7.x work (`I7`–`I10`, `B0`–`B3`) follows one package per release
  starting at **0.7.4** (new packages use descending letters, `Z`, `Y`, `W`…).

---

## ABI compatibility status

ABI work is measured by reference gates, not by a percentage claim. Current
measured values (Win64 and Linux, stage 1 built from `selfhost/`):

| Scope | Gate | Measured compatibility |
|---|---|---|
| Win64 MSVC layout: `sizeof`, `alignof`, field/base offsets, `vptr` placement, vtable shape | `selfhost/o6a_abi.ps1` — 87 checks vs. `clang++ -target x86_64-pc-windows-msvc -std=c++17` | **87 / 87 = 100%** |
| C++ interop at the C ABI boundary + matching MSVC layout + vtable virtual dispatch | `selfhost/o6a_interop.ps1` — 13 checks; C++ compiled for `x86_64-pc-windows-msvc` and linked with Vyn objects | **13 / 13 = 100%** |
| Linux x86_64 LP64 layout + IR: `long`, `max_align_t`, plain aggregates, `#pragma pack`, exact triple/data layout | `selfhost/o6b_m1.ps1` — 40 sizeof/alignof constants + 11 normalized structs vs. `clang++ -target x86_64-unknown-linux-gnu -std=c++17` (+ ELF `-c` check) | **M1 PASS** |
| Linux Itanium ABI: layout constants, base/vptr/EBO/tail layout, mangling, vtable/RTTI/thunks | `selfhost/o6b_m3.ps1` — 62 layout constants, 29 structs, 61 globals, 3 thunks, 17 mangled symbols vs. `clang++ -target x86_64-unknown-linux-gnu`; Linux C++ interop fixture | **M3 PASS** (interop 20/20 lines) |
| Linux platform-keyed golden baseline | `selfhost/check_golden.sh` / `selfhost/build.sh --golden` against `selfhost/golden/linux/` (`platform=linux`) | **PASS 1 214 fixtures / 14 366 checks / 0 failures** |
| Two-way C++ binding (I11, 0.7.2): standard MSVC/Itanium mangling, `extern "C++"`, struct by-value, free/member/ctor/dtor, vtable/RTTI | `selfhost/i11_binding.ps1` on 4 toolchains (Win64 clang++, Win64 MSVC `cl`+`link`, Linux clang++, Linux g++) | **PASS 4/4 toolchains** |
| Win64 platform-keyed golden baseline (0.7.2) | `selfhost/check_golden.ps1` against `selfhost/golden/win64/` | **PASS 1 198 fixtures / 14 184 checks / 0 failures** |
| Full C++ ABI: automatic C++ header parsing (`import cpp`), `std::vector` 24-byte layout / STL bitcast (`S11`), `union`, `const` overloads, virtual bases | target design / explicitly deferred (see `spec/deferred.md` §2.3) | **not yet matched** |

So the gated Windows/MSVC ABI surface is **87/87 + 13/13** across the two
Windows gates plus the 4-toolchain I11 binding gate, and O6b's Linux
LP64/Itanium surface is gated end-to-end. This is **not** a claim that the whole
C++ ABI is finished: Vyn now mangles standard C++ symbols and binds C++ declared
in `extern "C++"` blocks, but automatic C++ header parsing (`import cpp`,
`cpp::`), `std::vector` / STL layout (`S11`), `union`, `const`-overloaded
methods and virtual bases remain deferred, and Iris `std8_layout.py` still needs
the `slice` → `span` update. Linux golden `selfhost/golden/linux/` is keyed
`platform=linux` (1 214 fixtures / 14 366 checks); the Win64 baseline is at
**1 198 fixtures / 14 184 checks / 0 failures**.

---

## Core Language Features

- **Native Lifetime Annotations:** Express reference validity cleanly without awkward attribute wrappers.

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

- **Zero-Cost Abstractions:** Pure systems performance compiled directly to native code via LLVM.
- **Deterministic RAII & Explicit Moves:** Resources destruct automatically upon exiting scope; moved-out variables are tracked and verified at compile-time.

---

## Modern Compiler Pipeline

The `vyn` compiler architecture draws strong architectural inspiration from modern compilers (such as rustc):

```
Source (.vyn) ──► Lexer ──► Preprocessor ──► Parser ──► AST ──► HIR ──► MIR ──► LLVM IR ──► Native Binary
```

- **HIR (High-level IR):** Performs rigorous type inference, template instantiation, and semantic validation.
- **MIR (Mid-level IR):** Control Flow Graph (CFG) representation where borrow checking, lifetime verification, and safety validations occur.
- **LLVM IR:** Emits optimized intermediate representation to leverage world-class LLVM optimization and code-generation pipelines.

---

## VynInterpret

Unlike the restricted `constexpr` mechanisms in standard C++, Vyn features **VynInterpret**—a built-in, MIR-level tree-walking interpreter embedded directly within `vyn`.

- Executes MIR in memory with zero backend compilation overhead (`vyn --run <file.vyn>`), and backs the interpreter golden harness (`interpdrive`).
- Covers a subset of MIR: the gated interpreter baseline is 24 fixtures, and unsupported MIR constructs report errors (for example `VynInterpret v0.2: pointer index not yet supported`) instead of executing.
- Provenance carried by interpreter values is descriptive metadata only; it is not a memory-safety check and does not imply parity with the reference lifetime diagnostics.
- It is not a compile-time evaluation engine: `constexpr` and constant folding are handled in the HIR builder (`eval_const_expr` / `try_fold_constexpr_call`), not by the MIR interpreter.

---

## Self-Hosted Compiler (22 November 2026)

On **22 November 2026** Vyn reached full self-hosting: the `vyn` compiler is
written in Vyn and builds itself. The C++ implementation that hosted the
language until then has been retired from the repository; it remains in git
history at tag `0.5-baseline` together with its parity harnesses.

- **Bootstrap chain:** checked-in seed (`selfhost/bootstrap/vyn-stage0.exe`) →
  stage 1 → stage 2, with byte-identical objects, module interfaces and
  executables (`selfhost/build.ps1`).
- **Gates:** `selfhost/build.ps1 -SelfLink -Golden` (F2 + self-link + golden
  parity) and `selfhost/check_repro.ps1` (reproducible build).
- **CI:** `.github/workflows/selfhost-dogfood.yml` runs the whole chain with no
  C++ compiler and no CMake.
- **Bug-compat (H10):** every oracle bug listed in `selfhost/ORACLE_BUGS.md` is
  either reproduced on purpose (class A, with a regression fixture and a frozen
  golden record) or accepted with a documented reason; §9 there is the closing
  audit.

Requirements: Windows x64, PowerShell, and LLVM 21.1.6 (`clang++` on `PATH`, or
`LLVM_ROOT` pointing at the toolchain). The runtime object is built from
`std/rt.vyn` by the build script.

```powershell
# Build and verify the compiler with itself (no oracle, no CMake).
pwsh -NoProfile -File selfhost/build.ps1 -SelfLink -Golden
```

---

## Status & Documentation

Vyn is actively establishing its independent language specifications and foundational documentation following its departure from strict C++ conformance.

- **Compiler Status:** self-hosted as of 22 November 2026 (`selfhost/`); **0.7.2**
  shipped and stamped (tag `0.7.2`, 2026-12-28), after **0.7.1** and **0.7.0**
  (Olympia). It carries `P1` (LLVM `default<O2>` codegen + C vararg
  promotions), `I11` (source-level C++ ABI and two-way binding) and `X1`
  (`bench/` + [`docs/BENCHMARKS.md`](docs/BENCHMARKS.md)); **0.7.3** (`Z1`)
  measures the X1 benchmarks on **GitHub Actions CI/CD** for **Linux x64**
  (and re-measures Win64 there) in [PLAN.md](PLAN.md), then the remaining
  work (`I7`–`I10`, `B0`–`B3`) starts at 0.7.4.
  **Loki** continues safety research and **Iris** continues ABI work; both may
  use **0.7.2**.
- **Campaign shipped:** [Olympia](OLYMPIA_PLAN.md) is **0.7.0** — `O0`–`O5`
  done, `O5.5` Hecate (platform-keyed golden + Linux harness) done, `O6a`
  Demeter (Win64 MSVC ABI) done with **87/87** layout and **13/13**
  interop checks, `O6b` Persephone (Linux Itanium/LP64) M1–M4 done.
  **0.7.1** fixes the Iris layout/ABI findings and runs the Loki pack;
  **0.7.2** adds optimized codegen, direct C++ binding and the comparison
  benchmarks; golden is **1 198 / 14 184 / 0** (Win64) and
  **1 214 / 14 366 / 0** (Linux).
- **C++ binding & benchmarks:** [`docs/Interoperability/Cpp_Interoperability.md`](docs/Interoperability/Cpp_Interoperability.md)
  describes `extern "C++"` and the ABI in 0.7.2;
  [`docs/BENCHMARKS.md`](docs/BENCHMARKS.md) compares Vyn–C++, Rust–C++ and
  Zig–C++ on Win64 (build/link, runtime, size, glue, commands to reproduce).
- **ABI Redesign:** [vynlang/Iris](https://github.com/vynlang/Iris) — the Vyn ↔ C++
  ABI map, continuing on **0.7.2**. On Windows/MSVC the gated layout + vtable +
  C ABI surface is **87/87 + 13/13** and I11 binds C++ two-way on four
  toolchains; Linux Itanium/LP64 is gated under O6b (M1–M4 plus Linux C++
  interop 20/20). Automatic header parsing (`import cpp`), the 24-byte
  `std::vector` layout / STL bitcast, `union`, `const` overloads and virtual
  bases are not there yet. See [ABI compatibility status](#abi-compatibility-status)
  and [`spec/deferred.md` §2.3](spec/deferred.md).
- **Official Documentation:** Explore language fundamentals, syntax, and memory safety rules in [`docs/`](docs/).
- **Legacy Archive:** Historical documentation and previous C++-subset specifications are archived at [TheIvyProject/ivy (archive-2026-4-9)](https://github.com/TheIvyProject/ivy/tree/archive-2026-4-9).

---

## License

Vyn is distributed under the [Apache License 2.0](LICENSE).
