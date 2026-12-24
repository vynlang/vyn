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
> reproduces byte-identical objects, the golden suite pins 1 195 fixtures
> across 10 modes on Win64 (14 143 checks) and 1 211 fixtures / 14 327 checks on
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
- **Zero-FFI C++ interoperability (in progress).** Unlike Rust or Zig, the
  goal is for Vyn to share the native C++ ABI (Itanium on Unix-like systems,
  MSVC on Windows), so Vyn and C++ code call each other directly, without
  bindings or glue layers. On Windows/MSVC, the gated ABI surface is now
  **100/100 checks (100%)** across the layout/vtable reference gate (87/87) and
  the C ABI + layout + vtable interop gate (13/13); Linux Itanium/LP64 is also
  gated under O6b (LP64 layout/IR, runtime/link driver, Itanium
  mangling/vtable/RTTI/thunks and Linux C++ interop, plus a platform-keyed
  golden tree at **1 211 fixtures / 14 327 checks / 0 failures**); see
  [ABI compatibility status](#abi-compatibility-status). This is not yet full
  C++ ABI coverage: direct C++ member/free symbol mangling and the 24-byte
  `std::vector` layout are deferred, and 8 `std/` types wait on Iris. The
  mapping and gaps are tracked in [`spec/deferred.md` §2.3](spec/deferred.md)
  and **[Iris](https://github.com/vynlang/Iris)**.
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

## Hand-off notice (0.7.0)

**0.7.0 is the Olympia release and the hand-off version.** Feature work is
paused while two dependent projects continue:

- **Loki** — continues **safety research**.
- **Iris** — continues **ABI** work (the Vyn ↔ C++ ABI map).

**Both Loki and Iris are allowed to use this version (Vyn 0.7.0).** Build and
test against 0.7.0 and report findings against it. No new language features are
opened during the pause.

---

## Where the project is right now

**0.7.0 is shipped and stamped** (`vyn --version` → `0.7.0`, tag `0.7.0`,
2026-12-23). It is **[Olympia](OLYMPIA_PLAN.md)** — the debt-payment campaign
run after 0.6.0: `O0` audit baseline, `O1` arena, `O2` borrow counter, `O3`
`unsafe` vs `unverified`, `O4` `expected`/`discard`, `O5` `T&` accessors, `O5.5`
platform-keyed golden + Linux harness, `O6a` Win64 MSVC ABI (**87/87** layout,
**13/13** interop), and `O6b` Linux Itanium/LP64 ABI (M1–M4, including
`selfhost/golden/linux/` at **1 211 fixtures / 14 327 checks / 0 failures**).

**The project is paused and handed off:**

- **Loki** continues **safety research**.
- **Iris** ([vynlang/Iris](https://github.com/vynlang/Iris)) continues **ABI**
  work — the Vyn ↔ C++ ABI map and its gaps (see
  [`spec/deferred.md` §2.3](spec/deferred.md)).
- **Both are allowed to use this version — Vyn 0.7.0.** They should build
  against 0.7.0 and report findings against it; no new language feature is
  opened while the pause is in effect.

The language-completion plan (previously labelled 0.7.0) is shifted in
[PLAN.md](PLAN.md): the old 0.7.0 work is now **0.7.1**, 0.7.1 → **0.7.2**,
and so on. It remains paused before `I3b` (`I0`–`I2` and `I1d` are done; `I3`'s
`unverified { }` shipped via `O3` in 0.7.0); when work resumes, the campaign rules
(no feature before the safety/ABI hand-off closes) still apply.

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
| Linux platform-keyed golden baseline | `selfhost/check_golden.sh` / `selfhost/build.sh --golden` against `selfhost/golden/linux/` (`platform=linux`) | **PASS 1 211 fixtures / 14 327 checks / 0 failures** |
| Full C++ ABI: direct free/member symbol mangling, `std::vector` 24-byte layout, all 8 `std/` ABI types | no gate yet — explicitly deferred after the O6a/O6b scope locks | **not yet matched** |

So the gated Windows/MSVC ABI surface is **100/100 checks (100%)** across the two
Windows gates, and O6b's Linux LP64/Itanium surface is gated end-to-end. This is
**not** a claim that the whole C++ ABI is finished: Vyn's MSVC function mangling
still uses its frozen subset (not full C++ `?name@@...` with
access/calling-convention codes), direct C++ member/free name binding and
source-level `std::vector` compatibility are deferred, and 8 `std/` layouts wait
on Iris. Linux golden `selfhost/golden/linux/` is keyed `platform=linux`
(1 211 fixtures / 14 327 checks); the Win64 baseline stays untouched at
**1 195 fixtures / 14 143 checks / 0 failures**.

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

- **Compiler Status:** self-hosted as of 22 November 2026 (`selfhost/`); **0.7.0**
  (Olympia) shipped and stamped; language plan **0.7.1** (formerly 0.7.0) paused
  before `I3b` (`I0`–`I2` and `I1d` done; `I3` shipped via `O3`). Project paused
  and handed off: **Loki** continues safety research,
  **Iris** continues ABI work; both are allowed to use **0.7.0**.
- **Campaign shipped:** [Olympia](OLYMPIA_PLAN.md) is **0.7.0** — `O0`–`O5`
  done, `O5.5` Hecate (platform-keyed golden + Linux harness) done, `O6a`
  Demeter (Win64 MSVC ABI) done with **87/87** layout and **13/13**
  interop checks, `O6b` Persephone (Linux Itanium/LP64) M1–M4 done with
  `selfhost/golden/linux/` **1 211 / 14 327 / 0**; no new language feature is
  opened during the hand-off.
- **ABI Redesign:** [vynlang/Iris](https://github.com/vynlang/Iris) — the Vyn ↔ C++
  ABI map, continuing on **0.7.0**. On Windows/MSVC the gated layout + vtable +
  C ABI surface is **100%** (100/100 checks); Linux Itanium/LP64 is gated under
  O6b (M1–M4 plus Linux C++ interop 20/20); full C++ symbol mangling, the
  24-byte `std::vector` layout and 8 `std/` ABI layouts are not there yet. See
  [ABI compatibility status](#abi-compatibility-status) and
  [`spec/deferred.md` §2.3](spec/deferred.md).
- **Official Documentation:** Explore language fundamentals, syntax, and memory safety rules in [`docs/`](docs/).
- **Legacy Archive:** Historical documentation and previous C++-subset specifications are archived at [TheIvyProject/ivy (archive-2026-4-9)](https://github.com/TheIvyProject/ivy/tree/archive-2026-4-9).

---

## License

Vyn is distributed under the [Apache License 2.0](LICENSE).
