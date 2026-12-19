# O_NOTES — the Olympia campaigns (`O0`+)

Running notes for [OLYMPIA_PLAN.md](../OLYMPIA_PLAN.md).  One section per
campaign.  Every number names the command that produced it, and nothing here
changes the language.

The rule for this file: **a number without a command is not a number.**  If a
number below cannot be reproduced by the command next to it, the number is
wrong and this file is wrong — fix both, do not annotate.

## O0 — Zeus: the measurement gate

O0 changed no compiler code, no `spec/`, and no golden record.  It produced the
one thing every later campaign needs: a number that can be re-measured.

### The command

```powershell
pwsh -NoProfile -File selfhost/o0_audit.ps1 -Check
```

Static only: no driver, no build, no native code (pure PowerShell 7).  Exits 0
when the baseline holds and the negative corpus is consistent; exits 1 with the
failing line otherwise.  `-Json` for machine input, `-Explain` for the per-file
table, `-Coverage`/`-Split` as named slices.

Source set: **44 files** = 31 under `selfhost/{app,codegen,common,hir,mir,parsing}`
+ 13 in `std/`.  `corpus/` and `golden/` are never counted.

### The baseline (HEAD `f343e6b`, 2026-12-12)

| Measure | Value | What it answers |
| --- | --- | --- |
| `unsafe {` blocks | **1734** | how many blocks a campaign has to pay off |
| — `selfhost/` | **1673** | |
| — `std/` | **61** | `std/` is not exempt (L11) |
| blocks with `// O<n>:` reason | **0 / 1734** | the real denominator of L4' |
| logical lines | **40494** | |
| lines inside `unsafe` | **18124** | |
| **unsafe-free line coverage** | **55.24 %** | the number L10 says must not fall |
| — `selfhost/` | 55.60 % | |
| — `std/` | 45.00 % | `std/` is 10 points behind, and always will be unless someone looks |

Reason classes, **blocks tainted** and **sites** (calls) — two different
questions, both reported:

| Class | Meaning | Blocks | Sites |
| --- | --- | --- | --- |
| **N1** | manual allocation (`__vyn_alloc`/`__vyn_free`) | 219 | **1012** |
| **N2** | untagged union (`this.u.`) | 126 | **308** |
| **N3** | type-erasing cast (`(void*)`) | 62 | **102** |
| **N4** | raw deref / pointer member (`->`) | 156 | **415** |
| **N5** | rule-checking (`require_unsafe`) | 1 | 16 |

A block can hit several classes, so the block column sums to more than 1734.

### Three corrections O0 made to the plan

1. **1734, not 1737.**  Three `unsafe {` occurrences in `parser.vyn`
   (`:60`, `:3490` — comments — and `:3520` — inside a string) are not blocks.
   The old hand count was a raw regex; this script lexes strings and comments
   away first.  The plan's §0 number is corrected.
2. **Blocks nested inside blocks are blocks.**  The first version of this script
   counted 1607, because it matched a block, found its closing brace, and jumped
   past it — which skips every `unsafe {` that lives inside another one.  The
   difference (127 blocks) is exactly the nesting.  The fix: count every
   occurrence, and use brace matching only to measure each block's extent.
3. **N1 sites are 1012, not 1039.**  `__vyn_alloc` 457 + `__vyn_free` 582 is
   right, but 27 of those mentions sit in comments and strings (one of them in
   `std/rt.vyn`'s own notes), so the *call* count is 1012.  A campaign that
   budgets by 1039 would over-estimate its own work by 2.7 %.

The site column is what a campaign budgets against; the block column is what
"how much of this file is unchecked" means.  Neither replaces the other.

### What O0 measured that the plan could not

The **five largest blocks** (`-Explain`, no `-Top`), which the plan never looked
at:

| Lines | Site | Classes |
| --- | --- | --- |
| 515 | `mir/interpreter.vyn:3510-4024` | N1, N3, N4 |
| 299 | `mir/interpreter.vyn:2834-3132` | N1, N3 |
| 290 | `hir/hir_builder.vyn:398-687` | N1, N2 |
| 279 | `hir/hir_builder.vyn:10102-10380` | N1, N2, N4 |
| 269 | `parsing/module_io.vyn:1042-1310` | none |

The first four are **all N1** (plus others): each is one `unsafe` block that
builds a whole structure in a single go.  That is why O1 can remove more than any
other campaign — it attacks the blocks that are *large*, not only the ones that
are *many*.

The fifth block is the interesting one: **269 lines with no class at all**.  It
contains no allocation, no union, no cast, no `->` and no `require_unsafe`, yet
it is inside `unsafe` — which means either the block is unnecessary (and O3
should shrink it to nothing) or the classifier is missing a reason class.  O0
cannot tell which; it records the fact so O3 has to look.  **One block in 1734 is
unexplained, and that is the honest number.**

### Negative corpus — `selfhost/corpus/negative/`

12 programs that MUST be rejected, listed in `manifest.txt` with the diagnostic
they should produce.  The status column is **measured, not guessed**:

```powershell
pwsh -NoProfile -File selfhost/o0_negative.ps1 -Driver bin/vyn.exe
```

That script compiles every fixture in `--hir` mode and classifies it as
`accepted` (a false accept), `rejected-right` (the rule the fixture was written
for fired) or `rejected-wrong` (a *different* rule fired — the fixture is
measuring the wrong thing).  `-Update` rewrites `manifest.txt`; `-Check` in
`o0_audit.ps1` then verifies the set (every file listed, every listed file
present, every status one of the four known values, every `rejected-wrong` row
carrying the diagnostic that actually fired), because a set that drifts is worth
less than no set.

**Measured 2026-12-17 on `HEAD f343e6b` with `bin/vyn.exe`:**

| Status | Count | Fixtures |
| --- | --- | --- |
| `accepted` (**false accept**) | **7** | n1 use-after-free, n3 borrow escapes scope, n4 return-local-addr, n5 double-free, n7 borrow-then-mutate, n8 deref-null, n9 bitcast-sizes-differ |
| `rejected` (right rule) | **4** | n2 read-uninit, n6 use-after-move, n11 raw-write-through-ref, n12 mixed-ancient-borrows |
| `rejected-wrong` | **1** | n10 `unverified` borrow error — refused by the *parser* (`expected ';' after expression`), because `unverified` is not shipped until O3 |
| `unknown` | **0** | — |

**R-false-accept = 7/12 = 58.3 %.**  This is the first real number Olympia has to
reduce, and it is worse than the plan assumed in one way and better in another:
seven of twelve unsafe constructs compile today, but four of them are already
caught — the checks exist, they are simply bypassed wherever `unsafe` is in
scope.

`n10` stays `rejected-wrong` on purpose.  Its comment says so: it fails to parse
today, which is the correct outcome for the wrong reason, and **O3 must flip it
to `rejected` with the B1 code** when `unverified` ships.  Counting it as a catch
would inflate the "we refuse it" number without anyone catching anything.

**The set is frozen when O0 closes** (L8).  A new fixture arrives only with the
id of a real bug, and never inside the campaign using the set as its gate.

### What O0 did NOT measure, and why

| Measure | Why not | Who fills it |
| --- | --- | --- |
| **R-ref** | needs the compiler to compile `selfhost/` + `std/` and count files it refuses | the first campaign that runs a build |
| golden green at HEAD | needs a full build + golden run | whoever builds first — **still unverified** |
| `accepted` expiry enforcement | a document rule, not a measurement | review at each campaign close |

**R-false-accept is no longer on this list** — the `bin/vyn.exe` driver run above
filled it at O0 (7/12), which is why O1 has a number to hold flat instead of
inventing one.  What O0 still cannot do is run the **golden** suite, so the
`accepted` expiry and the 57 `ORACLE_BUGS.md` fixtures remain unverified until
the first full build.

R-ref's *method* is fixed here so it is not re-invented: compile every
`selfhost/**/*.vyn` and `std/**/*.vyn` with the driver, `files rejected / files
attempted`.  The number is meaningless until there is a driver that can compile
`std/` — `std/` currently has **no `.vym` interfaces** and 12 stale `.obj`
files, so `import vector;` fails with *module not found* for reasons that have
nothing to do with the language.  Fixing that is part of the first O1 build, not
of O0.

### §9 audit of ORACLE_BUGS.md — `accepted` now expires

Five `accepted` entries were inherited from H10 (M2, P5, B-C3, B-C19, B-R2).
`ORACLE_BUGS.md` §10 now gives each one an expiry campaign and the test that
closes it.  **P5 is closed at O0** — it is deliberate bug-compatibility with a
fixture, not debt, and leaving it in the `accepted` list would mean the list
never shrinks.

## O1 — Prometheus: the arena

O1 adds `std/arena.vyn` (bump-pointer arena) and migrates the compiler's
internal `__vyn_alloc` / `__vyn_free` use to it.  The runtime entry points
`__vyn_alloc` / `__vyn_free` (and the `__ivy_*` aliases) stay in `std/rt.vyn`
for FFI; internal runtime functions now call UCRT `malloc`/`free` directly
instead of going through the entry points.  No new `extern "C"` signature, no
new `__vyn_*` symbol, no public header (law §2.3 / ABI).

### What changed

- `std/arena.vyn`: `Arena { uint64 head_; }` with `alloc_bytes(long)`,
  `arena_free_all()` / `arena_reset()` (aliases `free_all()` / `reset()`).
  Chunks have a 32-byte header `ArenaChunk { next_, cap_, used_, pad_ }`,
  minimum 65 536 bytes, 16-byte aligned payload, and come from `alloc::Alloc`
  (which wraps the runtime allocator).  Old pointers never move: a request that
  fits no chunk reserves a fresh chunk.  The API spelling differs from the
  plan's `arena_alloc<T>` / free-function `arena_free_all()`: the bootstrap
  stage 0 only instantiates template **struct** methods from an imported module
  (`ArenaAlloc<T>.arena_alloc(arena)` / `.arena_alloc_array(arena, count)`),
  and transversal free functions are duplicated by the bootstrap's module
  merge, so `arena_free_all` / `arena_reset` are methods on `Arena` (with
  `free_all` / `reset` aliases).  Callers need no `unsafe` block to allocate or
  release; using the returned raw pointer is the caller's `unsafe` block.
- `std/alloc.vyn`: `Alloc.alloc_raw(uint64)` / `Alloc.free_raw(uint64)` live on
  a stateless struct (free functions in an imported module are re-serialized
  into every importing `.vym`, and the bootstrap merge does not deduplicate
  them across two modules that both import `alloc`; struct methods are
  deduplicated by struct name).  The parameter type of the `__vyn_alloc`
  declaration was aligned to the runtime's `uint64` (`unsigned long long`); the
  emitted object bytes are identical to the old `unsigned long` spelling on
  Win64 (verified: both compile to `declare ptr @__vyn_alloc(i64)` and produce
  the same `alloc.obj` SHA-256).
- `std/{rt,vector,string,hash_map,hash_set,unique_ptr}.vyn`: structs embed an
  `Arena`; `release()` calls `arena_.free_all()` and clears raw pointer fields
  inside `unsafe` with an `// O1: ...` reason.  `std/rt.vyn` internals use
  UCRT `malloc`/`free`.  `std/slice.vyn` drops unused allocator externs.
- `selfhost/`: token/lexer/diagnostics/pools, preprocessor, parser, HIR/MIR
  builders, interpreter, codegen/emitter, linker, module interface pools
  (`module_io.vyn`), pipeline/import scanner/CLI, and all driver programs
  (`lexdrive`, `ppdrive`, `astdrive`, `vymdrive`, `hirdrive`, `mirdrive`,
  `interpdrive`, `cgdrive`, `objdrive`, `linkdrive`, `selfedgeprobe`) use
  `Arena` / `Alloc`.  No manual `__vyn_alloc` / `__vyn_free` call sites remain
  in `std/` or `selfhost/` outside the runtime entry points, the `Alloc`
  wrapper, comments, and the interpreter/emitter name checks.
- `selfhost/app/pipeline.vyn` + `selfhost/app/main.vyn`: `Cg` now collects the
  `.obj` of modules imported transitively by imported modules (`dep_object_*`)
  and `link_executable` adds them, fixing link failures for `unique_ptr`
  (→ `alloc.obj`) and `vector` (→ `arena.obj` → `alloc.obj`) fixtures 248/249.
  `check_golden` re-baselines those two fixtures (`expected:O1`).
- `selfhost/build.ps1` prebuilds `alloc, arena, math, unique_ptr, vector` for
  the golden `std-vym` directory in dependency order; `$linkOrder` ends with
  `io, buildinfo, arena, alloc` to mirror `main.vyn`'s import order so
  `--self-link` and the harness link produce byte-identical executables.
- `selfhost/mir/mir.vyn`: the MIR `init-list` printer now prints the oracle's
  `int 0 [lt: unknown]` for a missing element (HIR index -1) instead of reading
  the expression pool with index -1.  The old read was out of bounds and only
  happened to spell the oracle's line under the malloc layout; the arena moved
  the pool and exposed it (fixtures 156, 157, 160).
- `selfhost/golden/manifest.txt`: `runtime_sha256` re-frozen to the O1
  `rt.obj` (see "Golden and repro gates"); O1 explicitly includes this
  manifest update.

### The numbers (code `6d0ef9f`, manifest `c32c374`, 2026-12-19)

Run directory: `D:\AppData\Local\Temp\opencode\o1build6\h95_bootstrap_20261219_121722_380_19312`
(stage 1 == stage 2, SHA-256 `CA050EB5037804D5B072EDCA52C975E7F4CD5CDBE27382E103386E011A719BFE`,
27 233 280 bytes).  The audit numbers below were measured on the same source
tree (they are static and unchanged by the last two commits, which only touched
`build.ps1` link order and the MIR printer).

| Measure | O0 | O1 | Command |
| --- | --- | --- | --- |
| files / logical lines | 44 / — | **45 / 40 226** | `pwsh -NoProfile -File selfhost/o0_audit.ps1 -Split -Coverage` |
| unsafe blocks (selfhost / std) | 1 734 (1 673 / 61) | **1 735 (1 667 / 68)** | same |
| blocks with `// O<n>: reason` | 0 | **35 / 1 735** | same |
| N1 / N2 / N3 / N4 / N5 blocks | — | 4 / 125 / 26 / 163 / 1 | same (`-Json`) |
| unsafe-free line coverage (std / selfhost) | 55.24 % | **55.94 % (45.52 % / 56.33 %)** | same |
| R-false-accept | 7/12 = 58.3 % | **7/12 = 58.3 %** (4 rejected-right, 1 rejected-wrong, 7 accepted) | `pwsh -NoProfile -File selfhost/o0_negative.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe` |
| R-ref (files accepted / attempted) | not measured | **44 / 45** | compile every `selfhost/**/*.vyn` (no `corpus/`, `golden/`) + `std/*.vyn` with stage 1 `-c` |
| RSS peak, pass 1 → pass 2 (max) | — | 81 195 008 → 81 559 552 B, **+0.45 %** | two passes over the same 45 files, sampling `WorkingSet64` every 2 ms per process |
| RSS peak sum, pass 1 → pass 2 | — | 1 089 318 912 → 1 093 042 176 B, **+0.34 %** | same |
| `o0_audit.ps1 -Check` | baseline 1 734/61/1 673 | **CHECK OK** after O1 rebaseline 1 735/68/1 667 | `pwsh -NoProfile -File selfhost/o0_audit.ps1 -Check` |

The single R-ref rejection is `std/start.vyn`: `export extern "C" int32 main()`
is rejected by the self-host driver with `expected a declaration after 'export'`
at `:21:8`.  The file is unchanged by O1 (last touched before O1) — it is a
pre-existing parser gap, not an arena regression.

The RSS numbers are per-process peaks over each of the 45 source files
(`selfhost/` without `corpus/` and `golden/`, plus `std/`), run twice back to
back with stage 1 `-c`.  Both passes stay within 0.45 %, under the 5 % limit.

### Golden and repro gates

Golden run dir above (run mode by mode with the same driver, runtime and
`std-vym`):

- `-Modes lex` → 1 167 checks, 0 failures, PASS
- `-Modes tokens` → 1 167 checks, 0 failures, PASS
- `-Modes ast` → 1 167 checks, 0 failures, PASS
- `-Modes hir` → 1 167 checks, 0 failures, PASS
- `-Modes mir` → 1 167 checks, 0 failures, PASS (after the `mir.vyn` zero-init
  fix; fixtures 156, 157, 160 were the only failures before it)
- `-Modes llvm` → 1 167 checks, 0 failures, PASS
- `-Modes c` → 3 501 checks, 0 failures, PASS
- `-Modes o` → 2 334 checks, 0 failures, PASS
- `-Modes run` → 48 checks, 0 failures, PASS
- `-Modes link` → 930 checks, 0 failures, PASS
- B-C3 / B-C19 / 24[789] fixtures: `check_golden.ps1 -Filter
  "h10_B-C3_addr_of_struct.vyn"` → 14 checks, 0 failures, PASS; `-Filter
  "h10_C19_record_across_call.vyn"` → 14 checks, 0 failures, PASS; `-Filter
  "24[789]_*"` → 42 checks, 0 failures, PASS.
- `rt.obj` built by stage 0/1 has SHA-256
  `DAFD7D2371211736B24EACE1CAAE0DBE632CC63F2F979FDDF8306F93EE807F45`
  (11 743 B).  The O0 manifest pinned `0C728BCF64B28E4CC84F2086A2D64A91A499D9E88F1784198A0B15982ECB31FD`,
  so `check_golden.ps1` warned (warning only, never a failure) because
  `std/rt.vyn` changed its internal allocation path in O1.  **O1 includes
  re-freezing that hash**: `golden/manifest.txt` now records the O1
  `runtime_sha256` above (size unchanged at 11 743 B), following the H10.6 /
  H10.8 precedent of updating the two manifest lines when the runtime changes.
  No golden record changed and `check_golden.ps1` no longer prints the runtime
  warning; the manifest edit was re-checked with
  `-Filter "h10_R2_format_stress.vyn"` (14 checks, 0 failures, PASS, no warning).
- `check_repro.ps1 -TempRoot D:\AppData\Local\Temp\opencode\o1repro2`: **REPRO
  PASS** — 91 artifacts (46 objects, 42 `.vym`, 3 executables) byte-identical
  between the two trees at different depths; stage 1 SHA-256
  `43FB54536FB9DD3D5E165C2131067EF9905923AC9973245FFF51AF1E6A780A27`.

### ABI verification

- `git diff f343e6b..HEAD -- '*.vyn' '*.h' '*.hpp'` adds **no new** `extern "C"`
  declaration or definition; the only signature text changed is
  `std/alloc.vyn`'s `unsigned long` → `unsigned long long` (byte-identical
  `alloc.obj`).
- No `.h`/`.hpp` file mentions `arena`/`Arena`.
- `std/rt.vyn` keeps `__vyn_alloc`, `__vyn_free`, all 41 `__vyn_*` entry
  points, and the `__ivy_*` aliases.

### §10 `accepted` expiry at O1

- **B-C3** — closed at O1.  The arena is compiler-internal only; target
  local structs remain stack `alloca`s.  Gate fixture
  `h10_B-C3_addr_of_struct` passes the golden gate (14/14 checks).
- **B-C19** — closed at O1.  Arena does not extend the lifetime of target
  record locals; codegen still emits stack allocas.  Gate fixture
  `h10_C19_record_across_call` passes the golden gate (14/14 checks).
- **B-R2** — closed at O1, keeping `malloc` with a documented reason.
  `__vyn_fmt_int` / `__vyn_fmt_float` allocate 32 / 64 B per format call and
  never free it.  The arena cannot absorb it in `std/rt.vyn` because the Vyn
  subset has no file-scope / `static` variable to hold a runtime-wide arena,
  and adding a global or a new `__vyn_*` symbol would create ABI surface that
  O1 forbids (plan §2.3).  Generated callers pass the formatted pointer
  straight to `_write` and never hold two results at once, so the leak is one
  bounded 32/64-byte block per format operation and matches the H10.8
  behaviour (R2: two formatted results are independent).  Accepted for the
  rest of Olympia and the compiler's lifetime as it stands; revisit only if a
  later campaign gives the runtime static state (O6a/O6b are the first
  candidates).  Not part of the O1 arena gate.
