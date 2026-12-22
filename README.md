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
> across 10 modes (14 143 checks), and every known compiler bug is written down in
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
  the C ABI + layout + vtable interop gate (13/13); see
  [ABI compatibility status](#abi-compatibility-status). This is not yet full
  MSVC C++ ABI coverage: direct C++ member/free symbol mangling and the 24-byte
  `std::vector` layout are deferred, and 8 `std/` types wait on Iris. Linux
  Itanium/LP64 has started with O6b-M1 (target selection, LP64 layout and
  Linux IR gate); runtime/linking, Itanium mangling/vtable/RTTI and
  `golden/linux/` are still ahead. The mapping and gaps are tracked in
  [`spec/deferred.md` §2.3](spec/deferred.md) and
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

## Where the project is right now

0.6.0 is shipped and stamped (`vyn --version` → `0.6.0`, tag `0.6.0`). **0.7.0
is paused on purpose.** Feature work stopped where it stood so the debt taken
on by self-hosting early can be paid off first: `has_mutable`, `unsafe` vs
`unverified`, the unsafe ratio, and the audit that decides when the work is
actually done. That campaign is **[Olympia](OLYMPIA_PLAN.md)**, and its first
law is that no new feature is opened while it runs.

Olympia does not start on its own. The order is:

1. **[Iris](https://github.com/vynlang/Iris)** — the Vyn ↔ C++ ABI map. Vyn
   matches neither native ABI today (see
   [`spec/deferred.md` §2.3](spec/deferred.md)), and Iris is where that mapping
   gets written down. Its job is to describe what Vyn's layout *is* (and to
   propose what 7.x should make it); it does not change layout, it does not
   pin an ABI, and it does not add RTTI.
2. **`O0`–`O5`** — the Olympia campaigns, run against that map, with every
   `std/` layout change logged for Iris to read back.
3. **`O5.5` (Hecate)** — the bridge for Linux: platform-keyed golden
   (`selfhost/golden/win64/`), path normalisation in diagnostics, and the Bash
   Linux harness (`selfhost/build.sh`, `selfhost/check_golden.sh`). No codegen
   changes; Linux end-to-end still needs a Linux seed and `golden/linux/`.
4. **`O6a` (Demeter)** — Win64 **MSVC / LLP64** ABI: layout, vtable/RTTI,
   `#pragma pack`, `noexcept` and member-template calls are in; ABI gate
   **87/87 (100%)**, interop gate **13/13 (100%)** in scope C ABI + layout +
   vtable.
5. **`O6b` (Persephone)** — Linux **Itanium / LP64** ABI: **M1** landed
   (`--platform linux-x64`, LP64 layout `long`=8/`max_align_t`=16, Linux LLVM
   IR/ELF object emission, `o6b_m1.ps1` gate); runtime/linking (M2), Itanium
   mangling/vtable/RTTI (M3) and Linux golden (M4) remain.

**No new language feature lands before Iris is finished.** That is a law of the
campaign, not a schedule slip: doing it the other way around means Olympia
shapes `std/` layout unconsciously, and Iris is left describing whatever
drifted.

---

## ABI compatibility status

ABI work is measured by reference gates, not by a percentage claim. Current
measured values on Windows (stage 1 built from `selfhost/`):

| Scope | Gate | Measured compatibility |
|---|---|---|
| Win64 MSVC layout: `sizeof`, `alignof`, field/base offsets, `vptr` placement, vtable shape | `selfhost/o6a_abi.ps1` — 87 checks vs. `clang++ -target x86_64-pc-windows-msvc -std=c++17` | **87 / 87 = 100%** |
| C++ interop at the C ABI boundary + matching MSVC layout + vtable virtual dispatch | `selfhost/o6a_interop.ps1` — 13 checks; C++ compiled for `x86_64-pc-windows-msvc` and linked with Vyn objects | **13 / 13 = 100%** |
| Full MSVC C++ ABI: direct free/member symbol mangling, `std::vector` 24-byte layout, all 8 `std/` ABI types | no gate yet — explicitly deferred after the O6a scope lock | **not yet matched** |
| Linux x86_64 LP64 layout + IR: `long`, `max_align_t`, plain aggregates, `#pragma pack`, exact triple/data layout | `selfhost/o6b_m1.ps1` — 40 sizeof/alignof constants + 11 normalized structs vs. `clang++ -target x86_64-unknown-linux-gnu -std=c++17` (+ ELF `-c` check) | **M1 PASS** |

So the gated Windows/MSVC ABI surface is **100/100 checks (100%)** across the two
gates. This is **not** a claim that the whole MSVC C++ ABI is finished: Vyn's
function mangling still uses its frozen MSVC subset (not full C++ `?name@@...`
with access/calling-convention codes), direct C++ member/free name binding and
source-level `std::vector` compatibility are deferred, and 8 `std/` layouts wait
on Iris. Linux is a separate campaign (O6b): the platform-keyed golden, Bash
harness and M1 LP64 layout/IR gate are in place, while the Linux runtime/link
driver, Itanium vtable/RTTI/mangling and `golden/linux/` have not landed yet.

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

- Executes MIR in memory with zero backend compilation overhead (`vyn --run <file.vyn>`).
- Enables advanced compile-time evaluation: pure code paths and side-effect-free calculations can run during compilation to embed direct values into output binaries.
- Guarantees full memory safety validation before execution.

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

- **Compiler Status:** self-hosted as of 22 November 2026 (`selfhost/`); 0.6.0
  stamped, 0.7.0 paused at `I1d`.
- **Campaign in progress:** [Olympia](OLYMPIA_PLAN.md) — `O0`–`O5` done,
  `O5.5` Hecate (platform-keyed golden + Linux harness) in place, `O6a` Demeter
  (Win64 MSVC ABI) in progress with **87/87** layout and **13/13** interop
  checks; `O6b` (Linux Itanium/LP64) has M1 (target selection + LP64 layout/IR
  gate) in place, with runtime/Itanium/golden milestones remaining; no new
  features until it closes.
- **ABI Redesign:** [vynlang/Iris](https://github.com/vynlang/Iris) — the Vyn ↔ C++
  ABI map. On Windows/MSVC the gated layout + vtable + C ABI surface is
  **100%** (100/100 checks); full C++ symbol mangling, the 24-byte
  `std::vector` layout and Linux Itanium/LP64 are not there yet. See
  [ABI compatibility status](#abi-compatibility-status) and
  [`spec/deferred.md` §2.3](spec/deferred.md).
- **Official Documentation:** Explore language fundamentals, syntax, and memory safety rules in [`docs/`](docs/).
- **Legacy Archive:** Historical documentation and previous C++-subset specifications are archived at [TheIvyProject/ivy (archive-2026-4-9)](https://github.com/TheIvyProject/ivy/tree/archive-2026-4-9).

---

## License

Vyn is distributed under the [Apache License 2.0](LICENSE).
