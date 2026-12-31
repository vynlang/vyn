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

## O2 - Athena: `has_mutable` becomes a counter

O2 turns the `has_mutable` boolean of `BorrowState` into a
`mutable_depth` counter (symmetric with `shared_count`) and makes
`release_borrows_in_scope` search the borrow-state pool innermost to
outermost, the same order as `check_borrow` / `check_assign_borrow`.
No `unsafe` / `unverified` behaviour changed, and the `unverified`
early-return policy stays as O3 left it to decide.

### What changed

- `selfhost/mir/mir_builder.vyn`:
  - `BorrowState.has_mutable` -> `mutable_depth` (struct stays 24 bytes:
    `name`, `shared_count`, `mutable_depth`).  Initialised to 0 in
    `add_borrow_state`; `check_borrow` / `check_assign_borrow` test
    `mut > 0`; a granted mutable borrow writes `mutable_depth = mut + 1`.
    `shared_count` keeps its symmetric `+ 1` / `- 1` counter.
  - `release_borrows_in_scope`: the state search loop is now innermost to
    outermost (`j = bs_n_ - 1; while j >= 0`, like the lookups) instead of
    the old outermost-to-innermost order recorded as the "measured
    asymmetry" in `H52_NOTES.md` 2.5.  A name has at most one state in the
    flat pool, so the order is unobservable; matching the lookup order
    removes the asymmetry.  A mutable release decrements `mutable_depth`
    only when it is > 0 (never below 0) and a shared release decrements
    `shared_count` only when it is > 0.
  - Accounting trace, only when `--audit-unsafe` is set (`audit_ != 0`):
    one `borrow:` line per granted/borrow release and one per scope that
    released something (`scope total <before> -> <after> ok`), plus
    `ACCOUNTING ERROR underflow '<name>'` if a release would go below 0 and
    `ACCOUNTING ERROR scope total <before> -> <after>` if a scope's counter
    sum does not return to its entry value.  The prefix is `borrow:` (not
    `audit:`) so `audit_unsafe.ps1`'s site taxonomy and counts (I2) do not
    change.  Normal compilation (no `--audit-unsafe`) is byte-identical to
    O1 apart from the two new fixtures below.
  - New builder fields `bas_` / `bas_n_` / `bas_cap_`: per-borrow-scope
    snapshot of the sum of all counters (`borrow_total()`), pushed in
    `push_scope` and popped in `pop_scope`, reset in `build_function`.
    The snapshot stack is allocated from the O1 arena and grown like the
    other scope stacks.
  - Eight new `unsafe` blocks (3 snapshot/read, 4 trace helpers, 1
    decrement), each with an `// O2: ...` reason line.
- `selfhost/o0_audit.ps1`: baseline rebaselined for the 8 new `unsafe`
  blocks - from `blocks=1735 / std=68 / sh=1667` to
  `blocks=1743 / std=68 / sh=1675`.
- New fixtures (provenance `expected:O2`, golden re-blessed):
  - `selfhost/corpus/mir/lifetime/o2_borrow_accounting_shared.vyn`: inner
    `const int32& b = x` takes `shared_count` 1 -> 2, inner scope returns
    it to 1, function scope to 0; two sequential blocks each take
    `mutable_depth` 0 -> 1 -> 0.  Exit 0.
  - `selfhost/corpus/mir/lifetime/o2_borrow_accounting_mut.vyn`: inner
    `int32& b = x` is rejected ("cannot create a second mutable reference
    to 'x'"), `mutable_depth` never reaches 2, the outer borrow survives
    the inner block (the later `x = 2` is rejected with "cannot assign to
    'x' - it is mutably borrowed"), and the function scope releases 1 -> 0.
- New script `selfhost/o2_accounting.ps1`: runs the driver with
  `--audit-unsafe -c` over `selfhost/corpus/mir/lifetime/*.vyn` and fails
  on any `ACCOUNTING ERROR`, negative counter, non-`ok` scope total, or
  missing symmetry check in the two fixtures (shared reaches 2 and returns
  to 1; two mutable 0 -> 1 grants; nested mutable rejected, outer survives,
  no `mutable_depth=2`).

### The numbers (code `3d389cd`, fixtures `6516557`, golden `3bdd8a0`, 2026-12-19)

Run directory from `selfhost/build.ps1`:
`D:\AppData\Local\Temp\opencode\o2build3\h95_bootstrap_20261219_151830_892_18340`
(stage 1 == stage 2, SHA-256 `76CF1E32705C625B0A607637B6D41C73B4C1C3EAF62D8FABF408651E20958AB6`,
27 235 840 bytes; seed hash
`89405B0DF24E9DBDD80045F633764BE14B8A9C6372DB25E0010E2CB6303D893C`).
`rt.obj` unchanged at `DAFD7D2371211736B24EACE1CAAE0DBE632CC63F2F979FDDF8306F93EE807F45`
(11 743 B), so `runtime_sha256` in `manifest.txt` did not move.

| Measure | O1 | O2 | Command |
| --- | --- | --- | --- |
| files / logical lines | 45 / 40 226 | **45 / 40 346** | `pwsh -NoProfile -File selfhost/o0_audit.ps1 -Split -Coverage` |
| unsafe blocks (selfhost / std) | 1 735 (1 667 / 68) | **1 743 (1 675 / 68)** | same |
| blocks with `// O<n>: reason` | 35 / 1 735 | **44 / 1 743** | same (`-Check`) |
| unsafe-free line coverage (std / selfhost) | 55.94 % (45.52 % / 56.33 %) | **55.95 % (45.52 % / 56.34 %)** | same |
| R-false-accept | 7/12 = 58.3 % | **7/12 = 58.3 %** (4 rejected-right, 1 rejected-wrong, 7 accepted) | `pwsh -NoProfile -File selfhost/o0_negative.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe` |
| borrow accounting | - | **files=25, borrow_lines=68, scope_lines=22, PASS** | `pwsh -NoProfile -File selfhost/o2_accounting.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe` |
| `--audit-unsafe` I2 sites | 469 sites / 1 185 files | **sites=469 files=1185 failed=414 diagnostics=414 errors=0 crashed=0 A=457 B1=20 B2=2 C1=0 C2=4** | `pwsh -NoProfile -File selfhost/audit_unsafe.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe -VymDir <runDir>\std-vym` |
| `o0_audit.ps1 -Check` | CHECK OK (1 735/68/1 667) | **CHECK OK** after O2 rebaseline 1 743/68/1 675 | `pwsh -NoProfile -File selfhost/o0_audit.ps1 -Check` |

R-ref is unchanged at 44/45: O2 adds no file under `selfhost/` (the two new
fixtures live under `selfhost/corpus/`, which R-ref never counts).

The accounting trace of the shared fixture (`--audit-unsafe -c`):

```text
borrow: ...o2_borrow_accounting_shared.vyn | borrow 'x' mutable_depth=0 shared_count=1
borrow: ...o2_borrow_accounting_shared.vyn | borrow 'x' mutable_depth=0 shared_count=2
borrow: ...o2_borrow_accounting_shared.vyn | release 'x' mutable_depth=0 shared_count=1
borrow: ...o2_borrow_accounting_shared.vyn | scope total 1 -> 1 ok
borrow: ...o2_borrow_accounting_shared.vyn | release 'x' mutable_depth=0 shared_count=0
borrow: ...o2_borrow_accounting_shared.vyn | scope total 0 -> 0 ok
borrow: ...o2_borrow_accounting_shared.vyn | borrow 'x' mutable_depth=1 shared_count=0
borrow: ...o2_borrow_accounting_shared.vyn | release 'x' mutable_depth=0 shared_count=0
borrow: ...o2_borrow_accounting_shared.vyn | scope total 0 -> 0 ok
borrow: ...o2_borrow_accounting_shared.vyn | borrow 'x' mutable_depth=1 shared_count=0
borrow: ...o2_borrow_accounting_shared.vyn | release 'x' mutable_depth=0 shared_count=0
borrow: ...o2_borrow_accounting_shared.vyn | scope total 0 -> 0 ok
```

The nested-mutable fixture prints one `borrow 'x' mutable_depth=1
shared_count=0`, one `release 'x' mutable_depth=0 shared_count=0` and one
`scope total 0 -> 0 ok`; the inner scope borrows nothing valid, so it
releases nothing and prints no `scope total` line, and no line ever has
`mutable_depth=2`.

### Golden and repro gates

Run with the driver, `rt.obj` and `std-vym` from the run directory above:

- `-Modes lex` -> 1 169 checks, 0 failures, PASS
- `-Modes tokens` -> 1 169 checks, 0 failures, PASS
- `-Modes ast` -> 1 169 checks, 0 failures, PASS
- `-Modes hir` -> 1 169 checks, 0 failures, PASS
- `-Modes mir` -> 1 169 checks, 0 failures, PASS
- `-Modes llvm` -> 1 169 checks, 0 failures, PASS
- `-Modes c` -> 3 507 checks, 0 failures, PASS
- `-Modes o` -> 2 338 checks, 0 failures, PASS
- `-Modes run` -> 48 checks, 0 failures, PASS
- `-Modes link` -> 930 checks, 0 failures, PASS
- `-Filter "o2_borrow_accounting_*"` -> 22 checks, 0 failures, PASS (both
  new fixtures across all dump, `c` and `o` modes after the last fixture
  comment edit was re-blessed with `update_golden.ps1 -Reason O2`).

The golden re-bless touches only the two new fixtures: `corpus.txt`,
`dump/{lex,tokens,ast,hir,mir,llvm}.txt`, `compile/{c.txt,o.txt,objects.tsv,preproc.tsv}`
and `manifest.txt` (`fixtures=1169`, `updated_reason=O2`, two provenance
lines `expected:O2`).  No record of an existing fixture changed, and
`check_golden.ps1` prints no runtime-mismatch warning (`runtime_sha256`
still `DAFD7D23...`).

- `check_repro.ps1 -TempRoot D:\AppData\Local\Temp\opencode\o2repro`: **REPRO
  PASS** - 91 artifacts (46 objects, 42 `.vym`, 3 executables) byte-identical
  between the two trees at different depths; stage 1 SHA-256
  `76CF1E32705C625B0A607637B6D41C73B4C1C3EAF62D8FABF408651E20958AB6`.

### What O2 did NOT change

- `unsafe` / `unverified` diagnostics and the `unverified` early-return
  policy are untouched (O3 owns them).
- `audit_unsafe.ps1` output is unchanged (same site counts as I2; the new
  trace lines use the `borrow:` prefix and only appear with
  `--audit-unsafe`).
- No ABI change: no `.vyn`/`.h`/`.hpp` signature changed; `rt.obj` hash is
  the O1 hash.

## O3 - Themis: `unverified { }` and `unsafe` = A + C2

O3 ships the `unverified { }` block and takes B1/B2 away from `unsafe`
(`I3` + `I3b` in `PLAN.md`).  After O3:

- `unsafe` grants A (raw operations) and still disables C2 (fixed-array
  bounds check, named debt) and C1 (MIR move guard); it no longer touches
  B1/B2.
- `unverified { }` suppresses B1 *messages* only; B2 bookkeeping always runs,
  C1 and C2 are not touched, and A is never granted.
- `unverified` is a **block** keyword only.  `unverified fn` is a clean parse
  error that names 0.7.1 / `I7`; it never grants A.

### Decision after O2: still no early-return

O2 made `has_mutable` a counter, which removed the original reason §7.3
gave for rejecting early-return (a boolean could be overwritten and release
to 0).  O3 re-checked and **still chose no early-return**:

- `register_borrower`'s `unsafe_depth_` guard is removed outright (B2 must
  run for every granted borrow, in `unsafe` too), so an early `return true`
  in `check_borrow` would register an `ar_` entry without bumping
  `bsc_`; `release_borrows_in_scope` would then subtract without a matching
  increment -> negative accounting (measured in O2's probe table).
- Instead, each of the four B1 reject branches checks `in_unverified()`
  right before `diag()`: when true it records the audit site (if
  `audit_ != 0`) and returns `false`/`return` without changing state; when
  false it emits the diagnostic exactly as before.  On a reject `shared_count`
  and `mutable_depth` do not move and no `ar_` is written; the caller only
  calls `register_borrower` when `allowed` (`mir_builder.vyn:2930`/`:2932`).
  `add_borrow_state` (`:1314`) still creates an empty 0/0 entry before the
  checks, harmless and balanced.
- B2 (`register_borrower` / `release_borrows_in_scope`) runs everywhere, so
  `o2_accounting.ps1` stays green with the larger borrow counts below.

### What changed

- `selfhost/parsing/lexer.vyn`: `unverified` keyword.
- `selfhost/parsing/ast.vyn`: `AStmt` kind 18 (`unverified {}`) plus dump.
- `selfhost/parsing/parser.vyn`: `parse_statement` / `parse_top`; block form
  only; `unverified fn` reports
  `'unverified fn' is not supported yet (planned for 0.7.1 / I7); ...`
  (`:3481`, `:5434`).
- `selfhost/hir/hir.vyn` + `hir_builder.vyn`: `HStmt` kind 15 (no new
  `HStmt` field; stride stays 136) and dump; `unverified` never calls
  `require_unsafe`.
- `selfhost/mir/mir_builder.vyn`:
  - `unverified_depth_`, `in_unverified()` (`:1285`, reads
    `unverified_depth_ > 0`), `st_unverified` (`:3090`) beside `st_unsafe`
    (`:3077`); reset per function at `:756` and `:3738` like `unsafe_depth_`.
  - Removed the 5 `unsafe_depth_` guards in `check_borrow` (`:1295`),
    `check_assign_borrow` (`:1400`), `register_borrower` (`:1464`),
    `check_return` (`:1684`) and `check_ref_binding` (`:1810`); kept
    `check_store` (`:1859`, guard `:1860`, I4) and the two C1 guards
    (`:2205`, `:2466`, `mark_moved_out` `:2491`); C2 in `emitter.vyn`
    (`:958`, guard `:960`, call `:2579`) untouched.
  - B1 audit sites now fire only under `in_unverified() && audit_ != 0`
    (`check_borrow` `:1324`/`:1340`/`:1368`, `check_assign_borrow`
    `:1428`/`:1444`, `check_return` `:1736`/`:1765`/`:1785`,
    `check_ref_binding` `:1838`), so `unsafe` records no B1/B2 at all.
- Migration (one file per commit): 9 `selfhost/` files (`app/imports`,
  `app/main`, `app/pipeline`, `codegen/codegen`, `codegen/emitter`,
  `mir/interpreter`, `parsing/module_io`, `parsing/preprocessor`, plus
  `mir/mir_builder.vyn`) and `std/unique_ptr.vyn` (`release()` wrapped in
  `unverified { unsafe { ... } }` with an `// O3:` reason).  Pure-B1 blocks
  became `unverified { }`; mixed A+B1 blocks became
  `unverified { unsafe { ... } }`.  10 corpus fixtures were wrapped the same
  way.  `std/start.vyn`'s parse failure (`export extern "C"`) is pre-existing
  and untouched; R-ref stays 44/45.
- 12 new fixtures (all `expected:O3`):
  - positive: `mir/lifetime/o3_unverified_borrow.vyn`,
    `o3_unverified_return.vyn`, `o3_unverified_ref_temp.vyn`,
    `o3_unverified_nest.vyn`, `o3_unverified_accounting.vyn`;
  - negative: `o3_borrow_rejected.vyn`, `o3_return_rejected.vyn`,
    `o3_ref_binding_rejected.vyn`, `o3_move_hir_rejected.vyn`,
    `o3_move_c1_rejected.vyn`, `o3_no_a_rejected.vyn`,
    `parser/err/o3_unverified_fn.vyn`.
- Corpus negative (`o0_negative.ps1`, `corpus/negative/manifest.txt`):
  `n7` now also expects `mutably borrowed` (rejected: `cannot assign to 'x'
  - it is mutably borrowed`), `n10` rejected (`use of moved-out variable
  'x'`); the manifest writer emits UTF-8 LF/no-BOM and the driver output is
  decoded as UTF-8.

### The numbers (2026-12-20)

Run directory from `selfhost/build.ps1 -SelfLink -Golden` with the refreshed
seed:
`D:\AppData\Local\Temp\opencode\o3final\h95_bootstrap_20261220_083712_667_19064`
(stage 1 == stage 2 == self-link, SHA-256
`685EC500E77775A012A2D8C33F20810FFB87383F4D07912F3E260259041BAE8F`,
27 239 424 B, version `0.6.0 (a24ea5134310)`; `rt.obj` unchanged at
`DAFD7D2371211736B24EACE1CAAE0DBE632CC3F2F979FDDF8306F93EE807F45`,
11 743 B).  `--- BOOTSTRAP PASS ---`, golden 13 969 checks / 0 failures.

Seed refresh: `selfhost/bootstrap/vyn-stage0.exe` is the O3 stage 1
`B643661C6F3796002B12520199911AA43D495C6949CF307586B63390F402047A`
(27 239 424 B, built on `ebbcd48`).  The previous seed `89405B0D…` cannot
parse `unverified`, so O3's first stage 1 came from a transitional O3
compiler; re-bootstrapping from the refreshed seed passes stage1 == stage2
(the hash above differs only in the embedded git stamp: `ebbcd48` in the
seed vs `a24ea51` in the final build).

| Measure | O2 | O3 | Command |
| --- | --- | --- | --- |
| files / logical lines | 45 / 40 346 | **45 / 40 430** | `pwsh -NoProfile -File selfhost/o0_audit.ps1 -Split -Coverage` |
| unsafe blocks (selfhost / std) | 1 743 (1 675 / 68) | **1 723 (1 655 / 68)** | same |
| blocks with `// O<n>: reason` | 44 / 1 743 | **44 / 1 723** | same (`-Check`) |
| unsafe-free line coverage (std / selfhost) | 55.95 % (45.52 % / 56.34 %) | **56.03 % (45.52 % / 56.43 %)** (`unverified_lines=1017`) | same |
| R-ref | 44/45 | **44/45** (unchanged) | compile all `selfhost/` + `std/` |
| R-false-accept | 7/12 = 58.3 % (4 rejected-right, 1 rejected-wrong, 7 accepted) | **6/12 = 50.0 %** (n2/n6/n7/n10/n11/n12 rejected-right, 0 rejected-wrong, n1/n3/n4/n5/n8/n9 accepted) | `pwsh -NoProfile -File selfhost/o0_negative.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe` |
| borrow accounting | files=25, borrow_lines=68, scope_lines=22 | **files=36, borrow_lines=107, scope_lines=35, PASS** | `pwsh -NoProfile -File selfhost/o2_accounting.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe` |
| `--audit-unsafe` corpus | sites=469 files=1185 failed=414 diag=414 errors=0 crashed=0 A=457 B1=20 B2=2 C1=0 C2=4 | **sites=479 files=1197 failed=423 diagnostics=423 errors=0 crashed=0 A=457 B1=32 B2=0 C1=0 C2=4** | `pwsh -NoProfile -File selfhost/audit_unsafe.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe -VymDir <runDir>\std-vym` |
| `--audit-unsafe` selfhost | - | **sites=5570 files=31 failed=0 diagnostics=0 errors=0 crashed=0 A=5442 B1=110 B2=0 C1=0 C2=30** | same with `-Corpus selfhost -Exclude corpus -VymDir <stage1>;<module dirs>;<runDir>\std-vym` |
| `--audit-unsafe` std | - | **sites=206 files=14 failed=1 diagnostics=1 errors=0 crashed=0 A=206 B1=0 B2=0 C1=0 C2=0** (the 1 failed file is `std/start.vyn`, pre-existing parse error) | same with `-Corpus std` |
| `o0_audit.ps1 -Check` | CHECK OK (1 743/68/1 675) | **CHECK OK** after O3 rebaseline 1 723/68/1 655 | `pwsh -NoProfile -File selfhost/o0_audit.ps1 -Check` |

B1/B2 audit lines checked against lexical `unverified { }` ranges: selfhost
110 lines, 0 outside; corpus 32 lines, 1 "outside" attributed to
`corpus/codegen/248_std_unique_ptr.vyn:70:13` which is actually
`std/unique_ptr.vyn:70` inside its `unverified { unsafe { ... } }`; std 0
lines.  `unsafe` produces **no** B1/B2 sites anywhere (B2 = 0; the 2 B2
sites O2 saw came from `unsafe` and are gone).

### Golden and repro gates

Run with the driver, `rt.obj` and `std-vym` from the run directory above
(`checks: 13969, failures: 0` — `GOLDEN CHECK PASS (1181 fixtures)`):

- `-Modes lex` -> 1 181 checks, 0 failures, PASS
- `-Modes tokens` -> 1 181 checks, 0 failures, PASS
- `-Modes ast` -> 1 181 checks, 0 failures, PASS
- `-Modes hir` -> 1 181 checks, 0 failures, PASS
- `-Modes mir` -> 1 181 checks, 0 failures, PASS
- `-Modes llvm` -> 1 181 checks, 0 failures, PASS
- `-Modes c` -> 3 543 checks (1 181 record + object + module interface), 0 failures, PASS
- `-Modes o` -> 2 362 checks (1 181 record + preprocessed file), 0 failures, PASS
- `-Modes run` -> 48 checks, 0 failures, PASS
- `-Modes link` -> 930 checks, 0 failures, PASS

Golden re-bless (all provenance lines `expected:O3`):

- 10 migrated fixtures re-blessed (wrapped form changes ast/hir/mir/llvm
  dumps), 12 new fixtures blessed in full modes (120 new records;
  `corpus.txt` +12 = 1 181), `248_std_unique_ptr.vyn` HIR dump updated
  (`unsafe` -> `unverified`); `manifest.txt` `fixtures=1181`,
  `updated_reason=O3`, `runtime_sha256` still `DAFD7D23...`.
- Every provenance line in `manifest.txt` shows `expected:O3`.

- `check_repro.ps1 -TempRoot D:\AppData\Local\Temp\opencode\o3repro`: **REPRO
  PASS** - 91 artifacts (46 objects, 42 `.vym`, 3 executables) byte-identical
  between the two trees at different depths; stage 1 SHA-256
  `31F8DC5C5C5CD89D21147ADE62FA9D383F0904C87218BF9C32941EA9F84A779E`
  (the repro clone's git stamp differs from the working tree's `a24ea51`).

### What O3 did NOT change

- C2 (fixed-array bounds-check suppression in `unsafe`) is untouched
  (`emitter.vyn:958`, `:960`, `:2579`; `I10`).
- C1 move guards stay in `mir_builder.vyn` and remain off inside `unsafe`;
  `unverified` runs them (tightening for migrated code).  *(0.7.1 / issue 0002:
  C1 now runs inside `unsafe` too — see `I_NOTES.md`, "I3b in 0.7.1".)*
- `check_store` keeps its `unsafe_depth_` guard (`:1860`, I4).
- `unverified fn`, provenance notes and `--warn-unverified-escape` are not
  shipped (0.7.1/I7, 0.7.2/I8).
- No ABI change: `rt.obj` hash and size are unchanged; no new `AFn` or
  function layout slot was added.

## O4 - Hermes: `expected` must-use, `discard`, provenance

O4 ships Ask 4 of Loki: an `expected<T, E>` result can no longer be dropped
implicitly, `discard e;` is the explicit escape hatch, and `discard` sites live
in the provenance side-table (whitelist ident->ident of `spec/ownership.md`
§7.6).  `std/expected.vyn` gains the minimum API (`has()`, `value_or()`,
`map()`) required by must-use.

### Decisions

- **Keyword, not attribute.** `discard` is a lexer keyword
  (`parsing/lexer.vyn`), parsed as AST statement kind 19 (`parsing/parser.vyn`,
  `parsing/ast.vyn`), lowered to HIR statement kind 16 (`hir/hir_builder.vyn`,
  `hir/hir.vyn`) and MIR `st_discard` -> eval instruction (`mir/mir_builder.vyn`).
  `discard;` and a missing `;` are source errors
  (`expected expression after 'discard'`, `expected ';' after 'discard'`).
- **Must-use lint is HIR-side.** An expression statement whose HIR expression
  has type `expected<T, E>` (exactly the three-field struct
  `hasValue`/`value`/`error`) is rejected with
  `unused expected value; use 'discard' to ignore it`; a `discard e;` statement
  is exempt.
- **Provenance is an arena side-table, not a pool field.** `HirBuilder` keeps
  `prov_kind_/prov_line_/prov_col_/prov_fn_/prov_name_` and
  `al_dst_/al_src_/al_fn_` (cap `ntoks + 64`), collected unconditionally.  The
  `--audit-provenance` CLI flag (`app/cli.vyn`, `app/main.vyn`,
  `app/pipeline.vyn`) only turns display on; it never changes semantics, borrow
  checks or diagnostics.  The ident->ident alias table is the §7.6 whitelist
  (plain assignment/initialization inside one function); `discard` prints
  `provenance: <file>:<line>:<col> | discard | <fn> | <name>[ <- <src> ...]` on
  stderr, with `<expr>` for a non-identifier expression.  No field was added to
  `HExpr`/`HStmt`/`AExpr`/`AStmt`/`BorrowState`/`ActiveRef`.
- **API.** `has()` and `value_or(T d)` are methods on `expected`; `map` is an
  exported free template function (`map<T, E, F>(r, f)`, explicit template
  arguments required).  `module_io.from_parser` skips free template functions
  (the `.vym` interface cannot carry their template parameter list), so
  `pipeline.splice_template_fns` copies exported template function records and
  bodies from the module source after `end_module_source`, next to the existing
  template-struct method splice.  `parse_export` records pool counts before and
  after `parse_template` so a template function after a template struct is
  still marked exported.
- **Coverage refactor.** The first O4 pass lowered unsafe-free coverage from
  56.03 % to 55.97 % because the new code lived inside `unsafe` blocks.  The
  display/splice code was split into safe walkers with tiny getters
  (`prov_*_at`, `al_src_at`, `ptr_text`, `raw_at`) and the `splice_template_fns`
  wrapper was removed; behaviour is unchanged and coverage rose to 56.16 %.

### Files and fixtures

- Code/config: `selfhost/parsing/{lexer,ast,parser,module_io}.vyn`,
  `selfhost/hir/{hir,hir_builder}.vyn`, `selfhost/mir/mir_builder.vyn`,
  `selfhost/app/{cli,main,pipeline}.vyn`, `std/expected.vyn`,
  `selfhost/build.ps1` (prebuilds `expected.vym` for the golden gate).
- New fixtures (all `expected:O4`, full modes):
  `codegen/o4_expected_discard.vyn` (`discard b;`, `discard make(3);`,
  `value_or`), `codegen/o4_expected_api.vyn` (`has`/`value_or`/`map` on success
  and error, prints `5 9`), `hir/type/o4_expected_drop_rejected.vyn`
  (implicit drop rejected at `10:5`), `parser/err/o4_discard_syntax.vyn`
  (missing `;` after `discard`).
- `selfhost/o4_provenance.ps1`: runs the driver with `--hir` over the discard
  and drop fixtures with the flag on/off; checks per-statement provenance lines
  (`b <- a <- r`, `<expr>`), flag-on/off HIR byte equality, and that the drop
  fixture is rejected identically without a provenance line.
- Docs: `spec/ownership.md` (§7.6/§7.7/§8), `docs/Language_Fundamentals/Statements.md`
  (Discard Statement), `docs/Standard_Modules/Expected.md` (API + must-use).

### The numbers (2026-12-20)

Run directory from `selfhost/build.ps1 -SelfLink -Golden` with the refreshed
O4 seed (`DBF69163…`):
`D:\AppData\Local\Temp\opencode\o4final\h95_bootstrap_20261220_101849_364_8016`
(stage 1 == stage 2 == self-link, SHA-256
`7F68604CC338189FD92C28F482A09B9F37FA4A65D085C7D71C9B4AF035451CF0`,
27 255 296 B, version `0.6.0 (41ab36db7bad)`; `rt.obj` unchanged at
`DAFD7D2371211736B24EACE1CAAE0DBE632CC63F2F979FDDF8306F93EE807F45`,
11 743 B).  `--- BOOTSTRAP PASS ---`; golden 14 019 checks / 0 failures.

Seed refresh: `selfhost/bootstrap/vyn-stage0.exe` is the O4 stage 1
`DBF69163F16A54A1BB4974D85D5020D5E845D5C5A436EDD71F2D7CA89336C5D6`
(27 254 784 B, built on `41ab36d`).  The previous O3 seed `B643661C…` cannot
lex `discard`; the final stage 1 built from that seed (`7F68604C…`) differs
from the checked-in seed only in the coverage refactor, and stage1 == stage2
still holds when bootstrapping from the refreshed seed.

| Measure | O3 | O4 | Command |
| --- | --- | --- | --- |
| files / logical lines | 45 / 40 430 | **45 / 40 787** | `pwsh -NoProfile -File selfhost/o0_audit.ps1 -Split -Coverage` |
| unsafe blocks (selfhost / std) | 1 723 (1 655 / 68) | **1 740 (1 672 / 68)** | same |
| blocks with `// O<n>: reason` | 44 / 1 723 | **44 / 1 740** | same (`-Check`) |
| unsafe-free line coverage (std / selfhost) | 56.03 % (45.52 % / 56.43 %) | **56.16 % (46.10 % / 56.54 %)** (`unverified_lines=1017`) | same |
| R-ref | 44/45 | **44/45** (unchanged) | compile all `selfhost/` + `std/` |
| R-false-accept | 6/12 = 50.0 % | **6/12 = 50.0 %** (unchanged: n2/n6/n7/n10/n11/n12 rejected-right, 0 rejected-wrong, n1/n3/n4/n5/n8/n9 accepted) | `pwsh -NoProfile -File selfhost/o0_negative.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe` |
| borrow accounting | files=36, borrow_lines=107, scope_lines=35 | **files=36, borrow_lines=107, scope_lines=35, PASS** | `pwsh -NoProfile -File selfhost/o2_accounting.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe` |
| `--audit-unsafe` corpus | sites=479 files=1197 failed=423 diagnostics=423 errors=0 crashed=0 A=457 B1=32 B2=0 C1=0 C2=4 | **sites=479 files=1201 failed=425 diagnostics=425 errors=0 crashed=0 A=457 B1=32 B2=0 C1=0 C2=4** | `pwsh -NoProfile -File selfhost/audit_unsafe.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe -Corpus selfhost/corpus -VymDir <runDir>\std-vym` |
| `--audit-unsafe` selfhost | sites=5570 files=31 A=5442 B1=110 B2=0 C1=0 C2=30 | **sites=5622 files=31 failed=0 diagnostics=0 errors=0 crashed=0 A=5494 B1=110 B2=0 C1=0 C2=30** | same with `-Corpus selfhost -Exclude corpus -VymDir <stage1>;<module dirs>;<runDir>\std-vym` |
| `--audit-unsafe` std | sites=206 files=14 A=206 B1=0 B2=0 C1=0 C2=0 | **sites=206 files=14 failed=1 diagnostics=1 errors=0 crashed=0 A=206 B1=0 B2=0 C1=0 C2=0** (pre-existing `std/start.vyn` parse error) | same with `-Corpus std` |
| `o0_audit.ps1 -Check` | CHECK OK (1 723/68/1 655) | **CHECK OK** (1 740/68/1 672, within 2 %) | `pwsh -NoProfile -File selfhost/o0_audit.ps1 -Check` |
| `o4_provenance.ps1` | - | **PASS** (`discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1`) | `pwsh -NoProfile -File selfhost/o4_provenance.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe -VymDir <runDir>\std-vym` |

The +52 `--audit-unsafe` sites in `selfhost/` are A sites from the new
provenance/splice code (raw pointer access inside `unsafe` blocks); B1 stays
110 and B2 stays 0.  The corpus grew by the 4 O4 fixtures (2 of them add
diagnostics), std is unchanged.

### Golden and repro gates

Run with the driver, `rt.obj` and `std-vym` from the run directory above
(`checks: 14019, failures: 0` - `GOLDEN CHECK PASS (1185 fixtures)`; 10/10
modes).  Golden re-bless for O4 touched only the 4 new fixtures:
`update_golden.ps1 -Reason O4 -Fixture "o4_*"` added 46 records, so
`corpus.txt` +4 = 1 185, `manifest.txt` `fixtures=1185`,
`link_fixtures=316`, `updated_reason=O4`, and the 4 provenance lines are
`expected:O4`.  Existing fixtures/golden bytes are unchanged
(`check_golden.ps1 -Filter "o4_*"` -> 50 checks / 0 failures; the template
filter also passed with no old fixture changes).

- `check_repro.ps1 -TempRoot D:\AppData\Local\Temp\opencode\o4repro`: **REPRO
  PASS** - 91 artifacts (46 objects, 42 `.vym`, 3 executables) byte-identical
  between the two trees at different depths; stage 1 SHA-256
  `7F68604CC338189FD92C28F482A09B9F37FA4A65D085C7D71C9B4AF035451CF0`
  (identical to the working-tree stage 1).

### What O4 did NOT change

- Provenance is still the partial `I8` piece: only `discard` sites and the
  ident->ident whitelist are collected.  Callee summaries, field/element
  access, casts, pointers and `--warn-unverified-escape` remain 0.7.2/I8.
- `map` requires explicit template arguments; `.vym` cannot carry free template
  function bodies, so they are spliced from source.
- No change to `promise`, borrow/lifetime rules, `unsafe`/`unverified`
  semantics, `rt.obj`, objects/preprocessed output of existing fixtures, or
  ABI.

## O5 - Hephaestus: `T&` reborrow, NLL-lite, accessor `T&`/`const T&`

O5 makes `T&` (C++ alias = Rust `&mut T`) and `const T&` (= `&T`) carry the
borrow semantics `spec/ownership.md` §3.1-§3.3 already documents, and moves the
`std/` object accessors from `T*` + `unsafe` to `T&`/`const T&` with no new
user syntax.  The compiler's own `T*` accessors are deliberately left for a
later pass (L11 is satisfied by `std/`, the place that sets the pattern).

### Decisions

- **NLL-lite is conservative last-use.**  A declared reference (`st_decl`,
  initializer kind 6, `type.is_ref`) is released right after the last statement
  in the same statement-list that mentions its name, and only when that last
  use comes **after** the declaration statement (`lu_at > decl_stmt`).  A
  reference that is never mentioned again has no last-use entry and keeps the
  old scope-exit behaviour, so `int32& r = x; int32& s = x;` still rejects with
  `cannot create a second mutable reference to 'x'`.  `scan_list(first, follow)`
  only walks one statement-list (`follow = 0` for a single-statement body);
  `scan_stmt_uses`/`scan_expr_uses` cover statement kinds 1-8, 11-12, 14-16 and
  expression kinds 8, 10-13, 15, 19-20.  Member receiver (`14`), unary (`9`),
  `delete` (`21`) and cast (`18`) are **not** recursed into, i.e. treated as
  "no use seen", which keeps borrows live longer (never shorter).
  `release_active_ref` is shared with the scope-exit path, so the
  `--audit-unsafe` trace format and `before == after` accounting are unchanged.
- **Reborrow.**  Binding a reference from an active reference variable
  (`st_decl` init kind 6 with an active ref, or `T&` argument to a `T&`
  parameter/initializer) calls `reborrow_into_l` on the original source and
  registers the borrower (`register_borrower_l`), raising `mutable_depth` when
  both are mutable and keeping shared when either side is `const`.  Parameters
  do **not** get state created for them (so `30c_param_mut_mut` still rejects).
  A call returning `T&`/`const T&` (`ex_call`, `ex_call` looks up the callee's
  first `type.is_ref` parameter) hands `rr_ok_/rr_src_/rr_mut_` to `st_decl`
  for the same treatment; `st_decl` resets `rr_*` before building the
  initializer.  `--audit-unsafe` shows the nested borrow as `mutable_depth=2`
  inside the callee and the release back to 1 at its scope end.
- **`const`-method overload (O5-D3).**  `Parser` keeps a per-method const flag
  in the side-table `mconst_` parallel to `mpool_` (no field added to
  `AFunction`; `push_method` now returns the method index), set by
  `parse_method_tail()` when the declaration ends in `const`.  `.vym` records
  the flag as a `#c` suffix on the method name (`ModMethod` 128 bytes,
  `strip_method_const` strips it before unescaping, `from_parser` reads it via
  `method_const_at`, `pipeline.merge_unit` copies it).  In HIR,
  `build_method_signature` types `this` as `const S&` for a const method;
  `rank_overload` ranks the receiver (`+100` for an exact const match, `+90`
  for a const method on a mutable receiver; a non-const method is rejected for
  a const receiver) and `resolve_overload` rejects a const receiver even when
  only one overload exists; `build_member` propagates `is_const` to the result
  type when the receiver is a value; `find_fn_sig` matches the `this` const
  flag; body selection uses `method_const_at`.  The emitter mangles a const
  `this` (`const T&`) as `ABV` (`AAV` for mutable).  MIR `ex_call` copies the
  result lifetime from the method receiver, so a const accessor can
  `return this.get();`.  The rewrite also fixed the stale HIR pool strides
  (`HFunction` 168→176, `HExpr` 152→160; the structs were already 176/160
  since I1d-10/H10.9).  `std/` now uses same-name overloads: `unique_ptr`
  `T& get()` + `const T& get() const`, `T& operator*()` +
  `const T& operator*() const` (no `cget`/`cref`); `vector`/`slice`
  `T& operator[](uint64)` + `const T& operator[](uint64) const` (no `at`);
  `hash_map` `get`/`get() const`, `operator[]`/`operator[] const`
  (no `cget`/`at`), with `hashKey`/`find_slot`/`contains` const.
- **`.vym` carries reference types.**  `ModuleWriter`/`ModuleReader` serialize
  `is_const`/`is_ref`/`ptr_depth` so `T&`/`const T&` method returns survive the
  import boundary (needed by `248`/`249` and the O5 fixtures).
- **Side tables, no pool fields.**  `MirBuilder` adds `lu_at_/lu_name_`,
  `su_name_/su_stmt_` and `rr_ok_/rr_src_/rr_mut_`, all arena-allocated; no
  field was added to `HExpr`/`HStmt`/`AExpr`/`AStmt`/`BorrowState`/`ActiveRef`.
- **`std/` accessors (L11).**  `unique_ptr`: `T& get()` + `const T& get() const`,
  `T& operator*()` + `const T& operator*() const`, `bool has_value() const`;
  the raw ownership boundary stays `T* release()`, `void reset(T*)`,
  `unique_ptr(T*)`.  `vector`/`slice`: `T& operator[](uint64)` +
  `const T& operator[](uint64) const`.  `hash_map`: `V& get(K)` +
  `const V& get(K) const`, `V& operator[](K)` + `const V& operator[](K) const`,
  lookup through internal `long find_slot(K) const` (slot index, no raw
  pointer).  Only four `T*`-returning `std/` functions remain and all are on
  the FFI/raw-ownership boundary: `unique_ptr.release`, `string.cstr`,
  `arena_alloc`, `arena_alloc_array`.  Every `T&` has a `const T&` counterpart
  with the same name.  `selfhost/` accessors were not migrated in O5.

### Fixtures and gate

- New fixtures (full modes, `expected:O5`):
  `mir/lifetime/o5_nll_release.vyn` (`mut_then_mut`, `shared_then_mut`,
  `last_use_in_decl` - the conservative reject at line 26),
  `mir/lifetime/o5_reborrow_ref.vyn` (`set(int32&)`, `Box{get/cget}`,
  `reborrow_inner`, `reborrow_param`, `method_accessor`),
  `mir/lifetime/o5_const_shared.vyn` (`read(const int32&)`, `Box{cget() const}`,
  `two_shared`, `const_param`, `const_method_accessor`, `const_write_rejected`
  - `cannot assign to const variable` at 36).
- Changed fixtures: `codegen/248_std_unique_ptr.vyn` (9 records),
  `codegen/249_std_vector.vyn` (8 records) - re-blessed with `-Reason O5`; no
  other golden record changed (`30*`, `90*`, `29_*`, `87_*`, `o2_*`, `o3_*`,
  `h10_H19*` checked with the O5 driver unchanged).
- Gate `selfhost/o5_borrow.ps1`: checks the NLL/reborrow/const trace and
  accounting, runs `o2_accounting.ps1` and `o0_negative.ps1`, recomputes R-ref
  over all `selfhost/` + `std/` modules and the L11 ratio/allowlist.
  `o0_audit.ps1 -Check` rebaselined to `blocks=1794, std=76, selfhost=1718`
  (+63 `mir_builder.vyn` unsafe pool accessors, +8 `std/` `const T&`
  counterparts).
- **O5-D1 teardown crash fixed (follow-up, 2026-12-20).**  The stage 1
  driver used to crash `-1073741819` after writing the object when compiling
  `selfhost/codegen/cgdrive.vyn -c` (~15 KB `.obj`, no `error:` line).
  Root cause: `MFunction` is 168 bytes (fifteen 8-byte fields plus the
  48-byte `AType`; `is_consteval` was added in H8.2) but `MirBuilder.setup`
  allocated `this.mu.fns` with a 160-byte stride
  (`selfhost/mir/mir_builder.vyn:694`).  For `cgdrive.vyn` (~1 200
  functions, `fn_cap` 1 215) the last `fns[i]` writes ran past the chunk into
  the next arena chunk, zeroing the header that holds
  `pm_lt_`/`pm_ltn_` (`next_`/`cap_`/`used_` = 0); `release() ->
  mb_.release() -> arena_.free_all()` then followed the corrupt `next_` and
  crashed.  Fix: stride 168 (`22d2645`) and the corrected size comment in
  `mir.vyn` (`b735375`).  Verification with the rebuilt stage 1:
  `cgdrive.vyn -c` exits 0 and writes the same 15 374-byte object (SHA256
  `8CAF67A61110E53FFA6BAF5305E42361C5AB68A37E4B6BD99A5477C4C0BCB984`);
  `o5_borrow.ps1` reports **0 teardown-crash**;
  `audit_unsafe.ps1 -Corpus selfhost` reports `files=31 failed=0 crashed=0`.
- **O5-D2 `export extern "C"` fixed (follow-up, 2026-12-20).**
  `parse_export` had no `extern` branch, so `std/start.vyn`'s
  `export extern "C" int32 main()` failed with
  `expected a declaration after 'export'`.  The branch now parses the
  `extern "C"` declaration or block through `parse_extern_c` and marks every
  function it adds as exported (`aa375ac`).  The emitter keeps the C symbol
  for `extern "C"` functions, including `main`, and skips the synthetic entry
  wrapper when the user's `main` is `extern "C"` (`2a772e6`); otherwise
  `std/start.vyn` emitted `@vyn_main` twice.  Fixture
  `selfhost/corpus/parser/module/18_export_extern_c.vyn` (`expected:O5`) and
  its full-mode golden records (`3e6911b`, `847922a`); the O5 gate now
  requires 45/45 R-ref with no refused file (`d745784`).  Verification:
  `std/start.vyn -c` exits 0 (`.obj` 569 B, `.vym` 55 B); `o5_borrow.ps1`
  reports R-ref **45/45** (0 refused, 0 teardown-crash);
  `audit_unsafe.ps1 -Corpus std` reports `files=14 failed=0 crashed=0`;
  golden 1 189 fixtures / 14 063 checks / 0 failures, bootstrap
  stage1==stage2 `544EEA4F…`, `check_repro.ps1` REPRO PASS (stage 1
  `544EEA4F…`), `o0_audit.ps1 -Check` OK, coverage 56.33 %.  Still open from
  O5: the no-`const`-overload limitation (`O5-D3`), recorded in
  `selfhost/ORACLE_BUGS.md` §1.8.
- **O5-D3 `const`-method overload (follow-up, 2026-12-20).**  New fixture
  `mir/lifetime/o5d3_const_overload.vyn` (full modes, `expected:O5`):
  `Box{get()/get() const/forward()/read()/bad()}` (writing a field in a const
  method rejects with `cannot assign to const variable` at 11:32),
  `mutable_receiver`, `const_receiver`.  `codegen/248_std_unique_ptr.vyn` and
  `codegen/249_std_vector.vyn` now call the const overloads through a `const`
  reference; `205_operator_index_ref.vyn`, `232_range_for_struct_range.vyn`,
  `233_range_for_struct_elem.vyn` and `o5_reborrow_ref.vyn` were re-blessed
  (the MIR now records the receiver lifetime, and const receivers print
  `const`).  Gate `o5_borrow.ps1` checks the const-method rejection and a
  positive/negative temp module (`const Box&` calls `get()`; the object
  mangles `?get@Box@@YAAVAAV@Z` and `?get@Box@@YAAVABV@Z`; a const receiver
  calling a non-const-only method reports `no matching overload for argument
  types`).  `o0_audit.ps1 -Check` rebaselined to `blocks=1801, std=76,
  selfhost=1725`; coverage stays 56.33 %.  Verification with the rebuilt
  stage 1 (`C17C742B…`): bootstrap stage1==stage2, `check_repro.ps1` REPRO
  PASS (91 artifacts, stage 1 `C17C742B…`), golden **1 190 fixtures /
  14 074 checks / 0 failures** (10/10 modes), `o5_borrow.ps1` PASS
  (fixtures=4, borrow accounting files=40 borrow_lines=134 scope_lines=42,
  L11 std 107/15=7.133 / selfhost 2106/19=110.842), `o4_provenance.ps1`
  PASS, `audit_unsafe.ps1` corpus `files=1206 failed=433 A=426 B1=31 C2=4`,
  selfhost `files=31 failed=0 A=5620 B1=96 C2=30` (B1 110→96: a method call
  now forwards its receiver's lifetime), std `files=14 failed=0 A=206`.
- **M2 closed (follow-up, 2026-12-20).**  The last `accepted` row in
  `ORACLE_BUGS.md` §10 (due at O3) is closed: the oracle's `serializeType`
  no longer exists, and `module_io.vyn` `type()` escapes the base name in
  every position while the reader `unesc`es it, because the `.vym` line format
  is space-delimited (M1 fixed the free-function return type in H10.15, so the
  format is uniform).  This is a disappeared oracle bug, not bug-compat.
  Verified: `check_golden.ps1 -Filter 17_export_long_long.vyn` on the stage 1
  `C17C742B…` driver gives 11 checks, 0 failures.  With M2 closed and P5
  (O0) and B-C3/B-C19/B-R2 (O1) already closed, `ORACLE_BUGS.md` §10 has
  0 `accepted`, 0 `open`, 0 overdue rows.
- **Reason comments for O4/O5 blocks (follow-up, 2026-12-21, `eac698c`).**
  The independent audit found only 44/1 801 unsafe blocks carried a
  `// O<n>: reason` line directly above (O1 35, O2 9, O3–O5 0).  Added 84
  reason comments (`// O4:`/`// O5:`) to the O4–O5 blocks in 9 files
  (`selfhost/app/pipeline.vyn` 1, `selfhost/hir/hir_builder.vyn` 14,
  `selfhost/mir/mir_builder.vyn` 55, `selfhost/parsing/module_io.vyn` 1,
  `selfhost/parsing/parser.vyn` 5, `std/hash_map.vyn` 2, `std/slice.vyn` 1,
  `std/unique_ptr.vyn` 4, `std/vector.vyn` 1).  `o0_audit.ps1` now reports
  **128/1 801** blocks with a reason; `unsafe` stays 1 801, coverage 56.33 %,
  R-false-accept 6/12 = 50.0 %, `o0_audit.ps1 -Check` OK.

### Measurements

| Measure | O4 | O5 | Command |
| --- | --- | --- | --- |
| files / logical lines | 45 / 40 787 | **45 / 41 594** (std 1 557, selfhost 40 037, after O5-D3) | `pwsh -NoProfile -File selfhost/o0_audit.ps1 -Split -Coverage` |
| unsafe blocks (selfhost / std) | 1 740 (1 672 / 68) | **1 801 (1 725 / 76)** (after O5-D3) | same |
| unsafe-free line coverage (std / selfhost) | 56.16 % (46.10 % / 56.54 %) | **56.33 % (46.82 % / 56.70 %)** (`unverified_lines=1017`) | same |
| R-ref | 44/45 | **45/45** (0 refused, 0 teardown-crash after O5-D1/D2 fixes) | `pwsh -NoProfile -File selfhost/o5_borrow.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe` |
| R-false-accept | 6/12 = 50.0 % | **6/12 = 50.0 %** (rejected-wrong 0) | same |
| borrow accounting | files=36, borrow_lines=107, scope_lines=35 | **files=40, borrow_lines=134, scope_lines=42, PASS** (after O5-D3) | `pwsh -NoProfile -File selfhost/o2_accounting.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe` |
| L11 T*/T& ratio | - | **std 107/15=7.133, selfhost 2106/19=110.842** (after O5-D3); std T* allowlist `release, cstr, arena_alloc, arena_alloc_array` | `o5_borrow.ps1` |
| golden | 1 185 fixtures / 14 019 checks | **1 190 fixtures / 14 074 checks / 0 failures** (10/10 modes, after O5-D3) | `pwsh -NoProfile -File selfhost/check_golden.ps1 -Driver <stage1> ...` |
| `check_repro.ps1` | REPRO PASS (91 artifacts) | **REPRO PASS (91 artifacts: 46 object, 42 .vym, 3 executable; stage 1 `C17C742B…`)** | `pwsh -NoProfile -File selfhost/check_repro.ps1 -TempRoot <dir>` |
| `o0_audit.ps1 -Check` | CHECK OK (1 740/68/1 672, within 2 %) | **CHECK OK (1 801/76/1 725)** (after O5-D3) | `pwsh -NoProfile -File selfhost/o0_audit.ps1 -Check` |
| `--audit-unsafe` corpus | sites=479 A=457 B1=32 B2=0 C2=4 | **sites=447 files=1206 failed=433 diagnostics=433 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=4** (after O5-D3) | `audit_unsafe.ps1 -Corpus selfhost/corpus` |
| `--audit-unsafe` selfhost | sites=5622 A=5494 B1=110 B2=0 C2=30 | **sites=5734 files=31 failed=0 diagnostics=0 errors=0 crashed=0 A=5620 B1=96 B2=0 C1=0 C2=30** (after O5-D3, with `-VymDir <stage1 dir>`) | `audit_unsafe.ps1 -Corpus selfhost -Exclude corpus -VymDir <stage1 dir>` |
| `--audit-unsafe` std | sites=206 failed=1 | **sites=206 files=14 failed=0 diagnostics=0 errors=0 crashed=0 A=206 B1=0 B2=0 C1=0 C2=0** | `audit_unsafe.ps1 -Corpus std -VymDir <std-vym>` |
| `o4_provenance.ps1` | PASS | **PASS** (`discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1`) | `o4_provenance.ps1 -Driver <stage1> -VymDir <std-vym>` |

On selfhost, B1 drops from 110 to 96 (and A rises 5599→5620) because
`mir_builder.vyn` now records the receiver's lifetime for a method call, so
`return this.get();` in the compiler's own accessors is accepted instead of
reported as an unknown lifetime; the new `method_const_at`/`set_method_const`
side-table accessors are A sites.  O5-D3 adds 127 selfhost logical lines
(parser `mconst_` side-table, `module_io` `is_const`, HIR overload ranking and
`const this`, MIR receiver lifetime, emitter `ABV` mangle), taking blocks from
1 794 to 1 801 and keeping coverage at 56.33 %; L11 selfhost `T&` count rises
from 17 to 19 so the ratio falls from 123.647 to 110.842 (still ≥ std 7.133).
The corpus `--audit-unsafe` run reports `sites=447 files=1206 failed=433
diagnostics=433 A=426 B1=31 B2=0 C1=0 C2=4` (the 433 failures are the negative
fixtures that are expected to be rejected).

### What O5 did NOT change

- No new user syntax (L1); `T*` stays in the language for FFI (`import c` files,
  runtime, DI).
- No `selfhost/` accessor migration; no tagged union.
- No `promise`, `unsafe`/`unverified` semantics, `rt.obj`, ABI, or existing
  fixture/golden byte change outside `248`/`249` and the three O5 fixtures.

## O5.5 - Hecate: golden keyed + path normalisation + Linux harness (bridging step, in progress)

Hecate is the bridge between Win64 (O6a) and Linux (O6b): it changes no
codegen.  The three preconditions from `OLYMPIA_PLAN.md` 2.5 are now in
code/harness; end-to-end Linux bootstrap still waits on a Linux seed (absent
until the driver can target Linux).

### Platform-keyed golden (d015bf6, ad9d246)

- The golden tree moved to `selfhost/golden/<platform>/`; `win64` is the
  existing baseline and its `manifest.txt` carries `platform=win64`.
- `check_golden.ps1`, `update_golden.ps1` and `freeze_golden.ps1` resolve the
  host platform (Windows -> `win64`, Linux -> `linux`), pick the matching tree
  by default, and fail if the manifest `platform=` does not match the host.

### Path normalisation (6adb958, ca8a56c)

- Diagnostics normalise generated paths before comparison: output root ->
  `<OUT>`, runtime -> `<RT>`, linker -> `<CLANG>`, `out.obj`/`out.o` -> `<OBJ>`,
  `app__tmp.obj`/`app__tmp.o` -> `<TMPOBJ>`, `<OUT>/app.exe` and `<OUT>/app` ->
  `<EXE>`, path separators before generated filenames become `/`, the PE-only
  `-Wl,/Brepro` is dropped, and CRLF folds to LF with one trailing newline.
  The separator rewrite is a narrow lookbehind/lookahead regex over
  `.vym|.obj|.o|.exe` filenames so LLVM IR escapes (`\00`, `\n`) are untouched.
- `update_golden.ps1` accepts `O5.5` as a reason token and uses `Write-Host`
  for progress (no result-list pollution once more than 200 jobs run).
- Win64 baseline re-blessed: 775 fixtures carry `expected:O5.5` in
  `compile/c.txt`, `link/diag.txt` and the four dump records; record keys and
  exits are preserved and the object-hash/preproc records are untouched.
  Full check after the re-baseline: **1 195 fixture / 14 143 check /
  0 failures**.

### Linux Bash harness (7edf75d, a30e535, df493ad, d6c6c8c)

- `selfhost/build.sh` is the Bash port of `build.ps1` (Linux only): stage 0
  seed -> stage 1 -> stage 2 with F2 byte equality, plus `--self-link`,
  `--golden`, `--stage0`, `--llvm-root`, `--temp-root`, etc.  It uses `.o` and
  `rt.o`, no `.exe` and no `/Brepro`; LLVM is discovered from `--llvm-root`,
  `$LLVM_ROOT`, the `clang++` symlink target, `llvm-config`/`llvm-config-N`
  or `/usr/lib/llvm-*`.  It rejects the checked-in Windows seed
  (`vyn-stage0.exe`) and fails clearly when
  `selfhost/bootstrap/linux/vyn-stage0` is missing.
- `selfhost/check_golden.sh` is the Bash port of `check_golden.ps1` with the
  same record/hash/diff semantics, the 5-worker cap, per-platform names and
  normalisation.  A small embedded `python3` (stdlib only) helper decodes the
  length-prefixed binary records and computes SHA-256.  A synthetic tree
  produced **51 checks / 0 failures**; mutation, platform-mismatch,
  parallel > 5 and missing-tree cases all fail with the expected message.
- `.gitattributes` pins `*.sh` to LF and `selfhost/bootstrap/linux/**` to
  binary.  `selfhost/bootstrap/README.md` documents the Linux harness and the
  missing Linux seed.

### Still open in O5.5

- The Linux seed (`selfhost/bootstrap/linux/vyn-stage0` + `.sha256`) is not
  checked in, and codegen still emits Windows-specific object names/linker
  flags; Linux `build.sh --golden` cannot run end to end yet.
- `selfhost/golden/linux/` does not exist yet; `check_golden.sh` fails clearly
  until a Linux driver can produce a `platform=linux` baseline.
- Bash ports of `update_golden.ps1` and `freeze_golden.ps1` are still needed
  to create/re-bless that baseline.

## O6a - Demeter: MSVC / LLP64 ABI on Windows (Olympia extension, in progress)

O6a opens one ABI campaign for **Win64 MSVC / LLP64** only.  O6b
(Itanium/LP64 Linux) stays blocked on golden keying, path normalisation and a
Linux build harness; the two platforms are separate campaigns and a binary has
one ABI, never two.  M1 below is the precondition and the ABI fixture gate;
**no codegen changed yet**.

### Decisions (M1)

- `long` is platform-dependent: **4 bytes (LLP64 / Win64)** mapped to `int32`
  on Win64, 8 bytes (LP64 / Linux x64) mapped to `int64` on Linux
  (`spec/types.md` 2.2).  Everything in `std/` that crosses the ABI must use
  fixed-width `int32`/`int64`, not `long`.
- ABI target for O6a is **MSVC**: vtable gets Complete/Object locators, the
  function mangling stays MSVC (`emitter.vyn:2274`), template-specialization
  mangling is added, layout follows MSVC rules including `#pragma pack`.
  O6a does **not** add `dynamic_cast`/`typeid`, RTTI, or new syntax.
- `max_align_t` is **8/8** on O6a (MSVC), 16/16 reserved for O6b.
  `selfhost/corpus/hir/type/sizeof_max_align.vyn` still pins 16/16 and will be
  re-blessed (with its reason recorded) when the emitter changes.
- The golden ABI fixture comes **before** any codegen change: a C++ reference
  compiled as MSVC defines the expected layout; the Vyn fixture must match it.

### Fixture and gate

- `selfhost/abi/o6a_abi_layout.vyn` - Vyn fixture, 45 output lines:
  `sizeof`/`alignof` for primitives (`char`, `short`, `int`, `long`, `long
  long`, `float`, `double`, pointer, `max_align_t`), struct layouts `S1`/`S2`/
  `S3`, nested `Inner`/`Outer`, single-inheritance `P` and multiple-inheritance
  `C`, including per-field byte offsets and `vptr` slot offsets.
- Field offsets are measured by zeroing the object, storing unique byte
  markers, and scanning the raw bytes; `vptr` offsets are measured by comparing
  8-byte words across three zero-field objects.  The unsafe blocks carry
  `// O6a:` reason comments.
- `selfhost/abi/o6a_abi_ref.cpp` - C++ reference with the same output;
  `clang++ -target x86_64-pc-windows-msvc -std=c++17` (placement new into a
  zeroed buffer to locate vtables).
- `selfhost/abi/expected.txt` - frozen golden (45 lines) produced by the
  reference.
- `selfhost/o6a_abi.ps1` - gate: builds and runs the reference, fails if the
  reference drifts from the golden (use `-Freeze` only when the reference
  itself changes deliberately), then compiles and runs the Vyn fixture and
  compares line for line.

### Baseline (stage1 O5 `C17C742B.`, 2026-12-21)

```powershell
pwsh -NoProfile -File selfhost/o6a_abi.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe -Runtime <runDir>\rt.obj -VymDir <runDir>\std-vym -Clang <clang++>
```

`o6a_abi: FAILED  lines=45 mismatches=18 (vyn lines=45)` - the 18 expected
mismatches before any codegen work:

| Item | Golden (MSVC) | Vyn today |
| --- | --- | --- |
| `prim long` | 4/4 | 8/8 |
| `prim max_align_t` | 8/8 | 16/16 |
| `S1` size/offsets | 24, `a` 0 / `b` 4 / `c` 8 / `p` 16 | 32, 0 / 8 / 16 / 24 |
| `Inner` size/align, `y` | 8/4, offset 4 | 16/8, offset 8 |
| `Outer` size/align, offsets | 16/4, `a` 0 / `in` 4 / `in.x` 4 / `in.y` 8 / `b` 12 | 32/8, 0 / 8 / 8 / 16 / 24 |
| `C` size/offsets | 40, `a` 8 / `b` 24 / `c` 32 | 24, 8 / 12 / 16 |
| `C` vptr slots | count 2 (offsets 0, 16) | count 1 (offset 0) |

`S2`, `S3` and `P` (including `P` vptr count 1 at offset 0) already match.
The gate must reach `PASS lines=45 mismatches=0` before O6a acceptance.

### Commits (M1)

- `6594028` `spec/types.md` - platform-dependent `long` row.
- `12d4339` `spec/deferred.md` - O6a MSVC/LLP64 open, O6b Itanium/LP64 blocked.
- `3e7f573` `selfhost/abi/` - fixture, C++ reference, golden expected.
- `ba65e32` `selfhost/o6a_abi.ps1` - ABI layout gate.

### What M1 did NOT change

- No codegen, emitter, parser, HIR, MIR or `std/` change; no golden fixture or
  manifest re-bless; `o0_audit.ps1` source set is untouched (it counts only
  `selfhost/{app,codegen,common,hir,mir,parsing}` + `std/`).
- `rt.obj`, existing golden and `check_repro.ps1` are untouched.

### Implementation: LLP64 sizes and MSVC layout (2026-12-21)

- `long` migration: `std/` and selfhost code that crosses the ABI use fixed
  `int32`/`int64` (`187010a`); fixture `249` re-blessed separately (`c530a95`).
- LLP64 (`hir_builder.vyn`, `emitter.vyn`): `long` = 4/4, `max_align_t` =
  8/8.  `long long` stays 8/8.
- MSVC struct layout (`layout_struct`/`layout_spec` in `hir_builder.vyn`,
  `%struct.` definitions and GEP paths in `emitter.vyn`): bases are **nested
  subobjects**, each occupying its whole `sizeof`.  A polymorphic struct with
  no polymorphic base owns its vptr at offset 0.  Otherwise the first
  polymorphic base in declaration order is the primary base at offset 0
  (sharing the vptr); remaining polymorphic bases follow in declaration
  order, then non-polymorphic bases in declaration order, then own fields.
  Empty Vyn structs stay 0 bytes.  Verified against
  `clang++ -Xclang -fdump-record-layouts -target x86_64-pc-windows-msvc`.
- `Emitter.setup` now copies the `MStruct` base-name pool fields
  (`bnames`/`bn_n`/`bn_cap`) into the copied `MUnit`; without them the
  emitter dereferenced a null pool as soon as a struct had a base.
- Behaviour fixtures updated for the new layout: `257` (`sizeof(Q)` 24), `258`
  (`max_align_t` 8, `S` 16), `260` (`D<int32>` 24, stride 24), `268` (`Q`/`r`
  24).
- Golden: 34 fixtures re-blessed selectively with `expected:O6a` (inheritance,
  polymorphic/vtable, template-base, sizeof/alignof and cnumber fixtures).
  Re-bless touched only fixtures whose output changed; four records corrupted
  by a transient loader error in the parallel re-bless were re-run.  Full
  golden: `checks: 14074, failures: 0`.
- ABI gate with the new stage1:
  `o6a_abi: PASS lines=45 mismatches=0 target=x86_64-pc-windows-msvc`.
- Bootstrap stage1==stage2 SHA `B97ABBDA…` (27 285 504 B);
  `check_repro.ps1` REPRO PASS (91 artifacts).
- `o0_audit.ps1 -Check` OK: unsafe blocks 1 823 (std 76 / selfhost 1 747),
  reasoned 128/1 823, coverage 56.57 % (`unverified_lines=1017`),
  R-false-accept 6/12 = 50.0 % (corpus unchanged).

### Commits (implementation)

- `8a54cf5` `hir_builder.vyn` - LLP64 sizes and MSVC base layout.
- `a02073c` `emitter.vyn` - MSVC nested struct layout and sizes, base-name
  pool copy in `Emitter.setup`.
- `e0ab85f` fixtures `257`/`258`/`260`/`268` - MSVC sizes.
- `e7d67b2` golden - 34 fixtures re-blessed (`expected:O6a`).

### Implementation: MSVC vtable, RTTI, comdat and thunks (2026-12-22)

- **Class-name mangling for vtable/RTTI**: `A` -> `A@@`, `N::A` -> `A@N@@`,
  `D<int>` -> `?$D@H@@`, nested `?$H@U?$W@H@@@@`, `N::D<int>` ->
  `?$D@H@N@@`.  Type codes cover pointers (`PEAH`, `PEBH`, `PEAPEBH`,
  `PEAPEAUA@@`, `PEAPEBUA@@`), bare `void` template arg (`X`), the scalar
  fixed-width types, `long double` (`O`), `long` (`J`/`K`), `long long`
  (`_J`/`_K`), `short` (`F`/`G`), `char` (`D`/`E`), `bool` (`_N`), `float`
  (`M`), `double` (`N`), enums (`W4<cm>@@`), structs/specializations (`U<cm>`)
  and the `H` fallback.  **Function mangling stays the existing MSVC mangler**;
  vtable/RTTI class names and by-value specialization signatures use the full
  specialization rules (see the next section).
- **Vtable layout**: one group per vtable root/base subobject.  A primary group
  gets `??_7<cm>6B@` (or `??_7<cm>6B<rootcm>@` for a base-rooted group), backed
  by a private unnamed constant `{ [K x ptr] }` in `comdat($"vt")`; the symbol
  is an `unnamed_addr alias ptr, getelementptr inbounds` at element 1, so the
  object vptr points after the Complete/Object locator.  The COL lives in
  `comdat(any)` as `{ i32 1, i32 g.off, i32 0, i32 RVA TD, i32 RVA CHD,
  i32 RVA COL }`; RVAs use `trunc (i64 sub nuw nsw (i64 ptrtoint ..., i64
  ptrtoint @__ImageBase ...)) to i32`.  External declarations are
  `@"??_7type_info@@6B@" = external constant ptr` and `@__ImageBase = external
  dso_local constant i8`.  Multiple inheritance emits a separate group for
  each polymorphic base, each with its own vptr/offset-to-top.
- **RTTI descriptors**: TypeDescriptor `??_R0?AU<cm>@8` with payload
  `".?AU<cm>\00"` in `[4+len(cm)+1 x i8]`; ClassHierarchyDescriptor
  `??_R3<cm>8` (`attrs=1` when there is more than one base or a base itself
  has `attrs=1`, `totalClasses = 1 + sum`); BaseClassArray `??_R2<cm>8`
  (`[total+1 x i32]`, DFS self then bases in declaration order);
  BaseClassDescriptor `??_R1<offcode>?0A@EA@<cm>8` (`offcode`: 0 -> `A@`,
  1..10 -> digit `'0'+(off-1)`, >=11 -> MSB-first hex digits mapped to
  `'A'+d` then `@`) with `{ RVA TD, total-1, off, -1, 0, 64, RVA CHD }` in
  `comdat(any)`.  Descriptors are deduplicated by `(si, off)` and collected
  for every reachable polymorphic root and its bases.
- **Thunks and virtual dispatch**: `lower_virtual_call` finds the static
  receiver struct, builds its vtable group, selects the slot by dispatch key
  via `vt_find_expr_slot` (first group with a matching key), and calls the
  slot's `MFunction` indirectly after loading the vptr/fpa/fnp.  Receiver and
  argument adjustments use the existing base ref/ptr adjust path.  A
  non-zero `recv_off - g.off` emits a deduplicated `internal` wrapper
  `__vyn_thunk_<id>(params)` that does `getelementptr i8, ptr %arg0, i64
  <adjust>` then tail-calls the implementation; thunks are keyed by
  `(fi, adjust)`.
- **Output order**: RTTI typedefs, comdat declarations, external symbols,
  backing vtables + COLs, TD/CHD/R2 per reachable struct, BCD descriptors,
  symbol aliases, then thunks.  `emit_vtables` returns immediately when the
  unit has no polymorphic struct, so non-polymorphic output is unchanged.
- **Unsafe narrowing**: the outer `unsafe` wrappers around the vtable/RTTI
  builder and emitter were removed; only reads of raw MIR/vtable records and
  pointer casts sit in small `unsafe` blocks.  `mb_finish()` returns `int64`
  and pointer-returning helpers cast inside tiny `unsafe` blocks;
  `vt_find_expr_slot` returns `int64` to avoid a lifetime false positive on a
  returned `const char*` from a name helper.
- **Golden**: 18 polymorphic fixtures re-blessed with reason `expected:O6a`
  (15 codegen fixtures: 235, 236, 237, 238, 239, 240, 254, 255, 256, 257,
  260, 261, 262, 268, 273; plus `07_sizeof_struct_virtual`,
  `15_sizeof_struct_virtual_base`, `13_virtual`).  Link output improves:
  `236_inherit_pure_virtual` now links and runs (2 records added), and `239`
  adds `C::fb` in its run output.  Full golden: **1 190 fixtures / 14 076
  checks / 0 failures**.
- **Verification**: ABI gate `o6a_abi: PASS lines=45 mismatches=0
  target=x86_64-pc-windows-msvc`; bootstrap stage1==stage2 SHA
  `F884DC80...` (27 324 416 B); `check_repro.ps1` REPRO PASS (91 artifacts:
  46 object, 42 `.vym`, 3 executable); `o0_audit.ps1 -Check` OK: `unsafe`
  blocks **1 920** (std 76 / selfhost 1 844), reasoned **128/1 920**, coverage
  **56.64 %** (`logical=43831`, `unsafe_lines=19004`, `unverified_lines=1017`),
  R-false-accept **6/12 = 50.0 %**.

### Commits (vtable/RTTI implementation)

- `f0b4b78` `emitter.vyn` - MSVC vtable/RTTI/comdat/thunk emitter, virtual
  dispatch lowering and unsafe narrowing.
- `01a4b56` golden - 18 polymorphic fixtures re-blessed (`expected:O6a`).
- `fa2dd7a` `o0_audit.ps1` - O6a rebaseline for the vtable emitter (`unsafe`
  1 920, coverage 56.64 %).

### Implementation: template specialization in function signatures (2026-12-22)

- **Signature mangling**: `emit_mangle_type` now calls a new helper
  `vt_emit_spec_value(t.base)` for struct types.  It scans the
  NUL-terminated type name for `<`; a template specialization by value emits
  `U` followed by the full MSVC class name via `vt_emit_class_range`
  (`Box<int32>` -> `U?$Box@H@@`, nested `Wrap<Box<int32>>` ->
  `U?$Wrap@U?$Box@H@@@@`).  Plain structs keep the old `H` fallback.
- **Scope unchanged**: pointers and references still mangle as `PAV`/`AAV`/
  `ABV` (class name not yet expanded there), and specialization scope names
  in function names remain escaped (`Box_int32_t_`) to avoid an ABI-wide
  golden churn.  Return values use the same simplified form as before (no
  `?A` prefix); only the by-value type code changed.  The only new `unsafe`
  block is the NUL-terminated scan in `vt_emit_spec_value` (marked `// O6a:`).
- **Symbols**: `?take@@YHU?$Box@H@@@Z`, `?take@@YHU?$Other@H@@@Z`
  (overloads of different specializations stay apart),
  `?give@@YU?$Box@H@@H@Z`, `?take_wrap@@YHU?$Wrap@U?$Box@H@@@@@Z`.
- **Golden**: new fixture `selfhost/corpus/codegen/275_spec_sig_mangle.vyn`
  covers by-value specialization params, return by value, nested
  specialization, overload distinction and `sizeof` checks (link/run exits 0).
  Ten existing fixtures re-blessed selectively with `expected:O6a`, each
  changing only `dump/llvm.txt` and `compile/objects.tsv`:
  `214_template_struct_param`, `212_template_struct_nested`,
  `249_std_vector`, `o4_expected_api`, `o4_expected_discard`,
  `05_param_type_order`, `05_param_type`, `05_pass_specialization`,
  `05_return_type`, `h10_T9_param_template_id`.  Full golden: **1 191
  fixtures / 14 090 checks / 0 failures**.
- **Verification**: ABI gate `o6a_abi: PASS lines=45 mismatches=0
  target=x86_64-pc-windows-msvc`; bootstrap stage1==stage2 SHA
  `54165D45...` (27 324 416 B); `check_repro.ps1` REPRO PASS (91 artifacts:
  46 object, 42 `.vym`, 3 executable); `o0_audit.ps1 -Check` OK: `unsafe`
  blocks **1 921** (std 76 / selfhost 1 845), reasoned **128/1 921**, coverage
  **56.64 %** (`logical=43852`, `unsafe_lines=19016`, `unverified_lines=1017`),
  R-false-accept **6/12 = 50.0 %**.

### Commits (template specialization in signatures)

- `O6a: Demeter - mangle template specialization by value` `emitter.vyn`.
- `O6a: Demeter - golden for specialization signature mangling` fixture 275 +
  10 selectively re-blessed fixtures (`expected:O6a`).

**Đã làm (`#pragma pack`, 2026-12-22).** Preprocessor nhận `pack()`, `pack(n)`,
`pack(push[, id][, n])`, `pack(pop[, id])`; giá trị hợp lệ 1/2/4/8/16, giá trị
khác bị bỏ qua; nhóm điều kiện không hoạt động không đổi pack và không phát
marker; `pop` rỗng hoặc sai id giữ nguyên pack; directive đang hoạt động phát
token tổng hợp `pragma_pack_<n>` mang source range của `#pragma` gốc để `-o .i`
giữ nguyên văn bản. Parser xử lý marker ở top level, thân struct, statement
(kind 14 no-op) và enum body; directive trong class body đổi pack cho khai báo
sau nhưng không đổi class đó (`decl_pack` chốt ở đầu `parse_struct`); pack được
lưu/khôi phục qua module source. `pack` lan qua `AStruct` (120 B),
`ModStruct` (88 B), `HStruct` (72 B), `MStruct` (88 B); `.vym` ghi marker
`#p<n>` ở cuối chỉ khi khác mặc định, reader không có marker mặc định 0,
specialization template copy `tpl.pack`. HIR chặn alignment bằng `cap_align(a,
pack)`; emitter dùng `pack_cap`, `struct_explicit`, `struct_align`/
`struct_size`/offset base đã chặn pack; struct explicit phát `type <{ ... }>`
với pad `[N x i8]` chèn giữa/cuối và GEP ánh xạ logical index qua
`phys_elem_index`. Round-trip `.vym` đã kiểm tay: pack=2 ghi `#p2`, struct
mặc định không ghi marker, module import biên dịch/link/chạy exit 0 và
`sizeof`/`alignof` đúng. Fixture `276_pragma_pack.vyn` cần thêm `#pragma vyn
cnumber` (để `char` biên dịch) và kỳ vọng `PAfterPop` 12/4 vì chuỗi `push/pop`
bắt đầu khi pack=4 nên `pop` cuối khôi phục 4 (clang xác nhận), rồi chạy thật
exit 0; ABI gate mở rộng 87 dòng phủ pack 1/2/4, reset, push/pop có/không id,
pop rỗng, giá trị sai, `WrapPk1` lồng, `PkV` vptr packed, `PkB` base packed.
Kết quả: ABI gate **PASS lines=87 mismatches=0**; golden **1 192 fixture /
14 104 check / 0 lỗi**; bootstrap stage1==stage2
`145767A005AFD8E9B5588D0E7312D63C229A23C4E88DC43F7036358E2C1A035A`
(27 342 848 B); `check_repro.ps1` REPRO PASS (91 artifact); `o0_audit.ps1
-Check` OK: `unsafe` **1 943** (std 76 / selfhost 1 867), reasoned
**128/1 943**, coverage **56.74 %** (`logical=44353`, `unsafe_lines=19187`,
`unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**. Commit:
`fc0f430` (ABI gate), `3824d91` (preprocessor), `a5f0986` (parser),
`1e78ece` (ast), `4242ab4` (module_io), `f086691` (pipeline), `17dc321` (hir),
`7922d28` (hir_builder), `85499a2` (mir), `d73acd4` (mir_builder), `7c80636`
(emitter), `05e094f` (fixture + golden).

### Implementation: `noexcept` propagation (2026-12-22)

- **Parser/AST**: `noexcept` is accepted after `)` on C-style free functions,
  declarations and templates, after the return type/lifetime and before
  attributes on the `fn` trailing-return form, mixed with `const`/`override`
  on methods/operators/member templates (`parse_method_tail`), and on
  constructors/destructors before the init-list/body/`=`/`;`.  `noexcept(true)`
  and other parenthesized non-false expressions set the flag;
  `noexcept(false)` clears it (`parse_noexcept_spec`).  The flag lives on
  `AFunction.is_noexcept`; the pool record is 272 B.
- **HIR/MIR**: `HFunction.is_noexcept` (176 -> 184 B) and
  `MFunction.is_noexcept` (168 -> 176 B) carry the flag through
  `hir_builder`/`mir_builder`; `selfedgeprobe` updates the MIR allocation.
  Dumps print a marker only when true: AST appends ` noexcept` after `)`;
  HIR/MIR append ` [noexcept]` after `function <name>` (and optional
  `[extern "C"]`).
- **Module interface**: `ModFunc` is 112 -> 120 B and `ModMethod` 128 -> 136 B.
  The writer appends `#n` to the name token only when the flag is set, after
  `#c` for const methods (`NBox::get#c#n`); the reader strips `#n` before
  `#c`/access markers, and records without the flag keep their exact bytes.
  Pipeline merge and extern-C/template splicing copy the flag.
- **ABI/mangling**: `clang++ -target x86_64-pc-windows-msvc` emits the same
  direct function symbols with or without `noexcept` (free, member, ctor,
  dtor, template), and Vyn has no function-pointer types, so the emitter and
  mangling are unchanged; existing symbols stay byte-identical.
- **Fixtures/golden**: new `selfhost/corpus/codegen/277_noexcept.vyn` covers
  C-style and trailing-return `noexcept`, `noexcept(true)`/`noexcept(false)`,
  an instantiated free template, ctor/init-list/dtor/const methods, a
  member template (call support added in the next section) and
  virtual/override; link/run exit 0 and
  LLVM symbols confirm no `noexcept` suffix.  New
  `selfhost/corpus/parser/module/19_export_noexcept.vyn` pins `#n`/`#c#n` in
  the `.vym` object hash.  Golden update added only 23 records and 2 TSV
  lines (`expected:O6a`), no re-bless; full golden **1 194 fixtures / 14 129
  checks / 0 failures**.
- **Verification**: ABI gate **PASS lines=87 mismatches=0
  target=x86_64-pc-windows-msvc**; bootstrap stage1==stage2 SHA
  `9D140D327F6D29845A87E2586C00BF6B3D580D620DE3F91516A526588CA30C71`
  (27 351 552 B); `check_repro.ps1` **REPRO PASS** (91 artifacts); `o0_audit.ps1
  -Check` OK: `unsafe` **1 944** (std 76 / selfhost 1 868), reasoned
  **128/1 944**, coverage **56.75 %** (`logical=44447`, `unsafe_lines=19224`,
  `unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**.
- **Known limitation**: exception tables are still out of scope.

### Implementation: member-function template calls (2026-12-22)

- **HIR**: the method branch of `build_call` handles both explicit
  member-template calls (`obj.method<T>(args)`) and deduced ones
  (`obj.method(args)`) when no ordinary method matches.
  `find_member_template_owner` searches the receiver's struct and then its
  bases (a derived declaration hides base templates), preferring an exact
  template-parameter/arity match, and records the declaring struct and
  constness via `method_const_at`.  `instantiate_fn_template` (shared with
  free templates) prepends the implicit `this` parameter (`Owner&`, const when
  the template is const), keeps pack offsets after `this`, forces non-extern
  linkage and copies `is_private`/`is_protected`.  Explicit calls instantiate
  with the explicit template arguments; deduced calls run
  `deduce_template_args` with the receiver skipped.  Both resolve the
  specialization through `resolve_overload`, so the existing const-receiver
  rule rejects a non-const template on a `const` object (`no matching overload
  for argument types`).  Diagnostics for a non-template name, excess template
  arguments, failed instantiation and failed deduction are unchanged.
- **Symbols**: specializations keep the existing MSVC-subset mangling, e.g.
  `Counter::take<int32_t>` emits `?take_int32_t_@Counter@@YHAAVH@Z` for a
  non-const `this`; const `this`, `noexcept` and inheritance (`der.take(1)`
  resolves `Base::take<int32_t>`) work as for ordinary methods.
- **Fixtures/golden**: `277_noexcept.vyn` now calls `c.take<int32>(1)` and the
  new `selfhost/corpus/codegen/278_member_template_call.vyn` covers explicit
  and deduced calls, distinct `int32`/`int64` specializations, const and
  const-reference receivers, `noexcept`, inheritance and multiple mangled
  symbols.  Golden update (`expected:O6a`) added 13 records and changed 8
  records over these 2 fixtures (plus 2 TSV lines) and added `278` to
  `corpus.txt`; no re-bless; full golden **1 195 fixtures / 14 143 checks /
  0 failures**.
- **Verification**: ABI gate **PASS lines=87 mismatches=0**; interop gate
  **PASS lines=13 mismatches=0 target=x86_64-pc-windows-msvc
  scope=c-abi+layout+vtable**; bootstrap stage1==stage2 SHA
  `C0D280ED9927B417D6303153E629D23337806D98824C2CAF63A3F1CA350A5A28`
  (27 374 592 B); `check_repro.ps1` **REPRO PASS** (91 artifacts);
  `o0_audit.ps1 -Check` OK: `unsafe` **1 951** (std 76 / selfhost 1 875),
  reasoned **128/1 951**, coverage **56.79 %** (`logical=44630`,
  `unsafe_lines=19286`, `unverified_lines=1017`), R-false-accept
  **6/12 = 50.0 %**.  Commits: `3ee4eb4` (HIR), `a7f8450` (parser comment),
  `e3db6e8` (277 fixture), `597729d` (278 fixture), `32415fd` (golden).
- **Known limitation**: exception tables remain out of scope.

### C++ interop acceptance shape (2026-12-22)

The original O6a wording ("a `.cpp` compiled by MSVC calls Vyn's
`std::vector`-like type without a wrapper") was narrowed rather than silently
relaxed.  Measured by compiling probes with
`clang++ -target x86_64-pc-windows-msvc -std=c++17` and listing symbols with
`llvm-nm`:

- Real clang/MSVC C++ symbols: `?free_add@@YAHHH@Z` (includes the
  calling-convention `A`), `?get@Counter@@QEBAHXZ` (const member),
  `?set@Counter@@QEAAXH@Z`, `??0Counter@@QEAA@XZ` / `??1Counter@@QEAA@XZ`,
  `?call_members@@YAHPEAUCounter@@@Z` (`PEAU` = pointer to struct).
- Current Vyn symbols (frozen MSVC subset mangling): free
  `?free_add@o6a_interop_probe@@YHHH@Z` (module-qualified, no `A`); members
  `?get@Counter@@YHABV@Z`, `?set@Counter@@YXAAVH@Z`, `?twice@Counter@@YHABVH@Z`
  (free-style signature with explicit `this`); ctor/dtor
  `?0Counter@@AEXAAV@Z` / `?1Counter@@AEXAAV@Z` (single `?`, `AEX` instead of
  `??0...QEAA...`); specializations `?push@vector_int32_t_@@YXAAVH@Z`, etc.
- Vtable shape **matches** clang MSVC: a `{ [K x ptr] }` backing array with
  `[COL, fn...]`, `??_7...@@6B@` alias to GEP +1, and the
  `??_R4`/`??_R0`/`??_R3`/`??_R2`/`??_R1` comdat records with RVA via
  `@__ImageBase`.  Only the method symbol names in the slots differ.
- Layout: Vyn `vector<int32>` is 32 B (`int32* data_; uint64 len_; uint64
  cap_; Arena { uint64 head_; }`); `std::vector` is the 24 B triple-pointer
  layout.  `std/` layout waits on Iris's mapping decision and is not changed.

Settled acceptance shape (recorded in `OLYMPIA_PLAN.md` §O6a and
`spec/deferred.md` §2.3):

1. A `.cpp` compiled for `x86_64-pc-windows-msvc` directly calls Vyn's
   `extern "C"` exports — no hand-written C shim.
2. The C++ mirror declares Vyn's `vector<int32>` layout (32 B, offsets
   0/8/16/24) and reads the fields Vyn wrote; a returned arena head proves the
   pushed buffer came from Vyn's arena.
3. C++ dispatches virtual methods through the MSVC vtable Vyn emitted, for
   both the base implementation and a derived override, without naming Vyn's
   mangled method symbol in the C++ object.

Gate: `selfhost/o6a_interop.ps1` compiles
`selfhost/abi/o6a_interop_vyn.vyn` with the driver, compiles
`selfhost/abi/o6a_interop_cpp.cpp` with clang++ (MSVC target), links both with
`alloc.obj`/`arena.obj`/`vector.obj` from `-VymDir` and `rt.obj`, runs the exe,
and compares stdout with `selfhost/abi/o6a_interop_expected.txt`.
Result: **PASS lines=13 mismatches=0 target=x86_64-pc-windows-msvc
scope=c-abi+layout+vtable** (exit 0).  No compiler source, golden, or audit
changes were needed for this task.

Explicitly deferred (out of O6a acceptance): direct C++ member/free-name
binding without the `extern "C"` boundary and source-level `std::vector`
compatibility.  Reconciling them means changing the frozen mangling (and/or
`std/` layout, pending Iris) plus a deliberate fixture-by-fixture golden
re-bless; this was rejected for O6a, not silently dropped.

### Still open in O6a

- Deferred, not part of O6a acceptance: direct C++ member/free-name mangling
  binding (no shim) and `std::vector`'s 24-byte layout.  Unblock requires the
  Iris `std/` layout lock plus a deliberate mangling decision and selective
  golden re-bless; O6a's accepted shape is the C ABI + layout + vtable gate
  above.
- 8-`std/`-type layout review (awaiting Iris's mapping decision; otherwise
  keep a separate layout and rename).
- Smaller ABI gaps: destructor scalar-deleting mangling (`??_E...WBA...`),
  `volatile`/top-level pointer `const` in `AType`, downcast base->derived
  adjustment in `vt_adjust_ptr`, and `?AU`/`?AV` plus specialization
  constructor-name handling.

## O6b - Persephone: Itanium / LP64 ABI on Linux (Olympia extension, complete)

### M1 - target selection, LP64 layout and Linux IR (2026-12-22)

`OLYMPIA_PLAN.md` §O6b (rev 29) split O6b into four milestones: M1 target
selection + LP64 layout + Linux IR (this step), M2 Linux runtime/driver/link
flags + ELF seed, M3 Itanium mangling/vtable/RTTI/base layout, M4 Bash
`update_golden`/`freeze_golden` ports + `selfhost/golden/linux/`.

**CLI and propagation.** A new selfhost-only `--platform <win64|linux-x64>`
flag selects the layout target (default `win64`); the legacy `--target
<itanium|msvc>` flag, usage text and help output are untouched.
`VYN_CLI_DUMP` adds `platform=linux-x64` only when the flag is set, so the
default dump stays byte-identical.  `CliArgs.platform` flows to
`Driver.platform_`, `Cg.platform_`, `HirBuilder.platform_` and
`Emitter.platform_`; `cgdrive` defaults to Win64.

**LP64 layout and IR.** On `linux-x64`, `long` is 8/8 (`i64`) and
`max_align_t` is 16/16 (`i128`, per `spec/vyn07.md:113`); Win64 keeps
`long` 4/4 (`i32`) and `max_align_t` 8/8 (`i64`).  Linux IR emits the exact
LLVM data layout and `target triple = "x86_64-unknown-linux-gnu"` right after
`; LLVM IR emitted by vyn`; Win64 IR has no header and stays byte-identical.

**Driver.** `--platform linux-x64 --llvm` emits Linux IR on Windows without
linking; `-c` writes an ELF `.o` (default extension) through
`ObjEmit.emit_text_for` using the `x86_64-unknown-linux-gnu` triple and LLVM
TargetMachine data layout.  Link mode fails clearly until M2 provides the
Linux runtime/linker flags; `--run` interpreter behavior is unchanged.

**Fixture and gate.** `selfhost/abi/o6b_linux_layout.vyn` emits 40 folded
`sizeof`/`alignof` constants (`long`, `max_align_t`, `S1`, `S2`, `S3`, `Inner`,
`Outer`, packed `Pk1`/`Pk2`/`Pk4`/`PkDef`, `WrapPk1`, `Al`) plus struct
definitions forced by locals; `selfhost/abi/o6b_linux_ref.cpp` is the headerless
C++ reference (with `__int128` standing in for Vyn's `max_align_t`).
`selfhost/o6b_m1.ps1` compares the Vyn IR with
`clang++ -target x86_64-unknown-linux-gnu -std=c++17 -S -emit-llvm -O0`:
exact data layout/triple, all constants, normalized struct fields (packing
padding `[N x i8]` expanded to `i8`), `long` -> `i64` and `max_align_t` ->
`i128`; it also checks the default Win64 IR on the same fixture and the ELF
`-c` output.

**Measurements (stage1 from seed, bootstrap F2 identical, SHA
`D01D554F...`, 27 376 640 B).**

- `o6b_m1.ps1`: **PASS constants=40 structs=11
  triple=x86_64-unknown-linux-gnu elf=ok win64_default=ok**.
- `golden/win64`: **1 195 fixture / 14 143 check / 0 lỗi** (no golden record
  changed); `o6a_abi.ps1` **PASS 87/87**; `o6a_interop.ps1` **PASS 13/13**.
- `o0_audit.ps1 -Check`: OK, `unsafe` **1 951** (std 76 / selfhost 1 875),
  reasoned **128/1 951**, coverage **56.81 %** (`logical=44723`,
  `unsafe_lines=19316`, `unverified_lines=1017`), R-false-accept **6/12 =
  50.0 %**.
- `check_repro.ps1` (git hash `445dc3b8f02d`): **REPRO PASS** — 91 artifact
  (46 object, 42 `.vym`, 3 executable); stage1/stage2 và self-link trùng SHA
  `247B62BE...`, 27 376 640 B.
- Commits: `22458ae` (cli), `5f00fdb` (pipeline), `633359b` (cgdrive),
  `fa819b8` (HIR LP64 sizes), `fd0cdb6` (emitter LP64/header), `e572844`
  (ObjEmit ELF), `f5eada9` (driver wiring), `f17e989` (Vyn fixture), `1fc6957`
  (C++ reference), `444b1be` (gate).

### M2 - Linux runtime, driver paths/link flags and ELF seed (2026-12-23)

**Host vs target.** M2 keeps every Windows byte intact by guarding host APIs
with `#ifdef __vyn_linux__`, which is predefined by the preprocessor only for
`--platform linux-x64`.  The emitter's skip of `extern "C"` declarations for
`__p___argc`/`__p___argv` is keyed by the *target* (`platform_ == 1`), not the
host, so a Windows stage 1 can cross-compile a Linux module that declares
those helpers.  Linux `main` captures `argc`/`argv` into
`@__vyn_argc_slot`/`@__vyn_argv_slot` and defines the two helpers; the
non-Linux entry point is unchanged.

**Runtime (`std/rt.vyn`).** Linux uses `write` (not `_write`), `gcvt` (not
`_gcvt`) with a normalisation pass that adds `.0` and pads exponents to two
digits so output matches Win64 (`2.0`, `1.5`, `1.0e+020`), `memmove`,
`strchr`, `getchar` for `__vyn_read_line`, and `<unistd.h>` instead of
`<io.h>`.  The Windows branch token stream is preserved: the generated Win64
`rt.obj` is still SHA-256 `DAFD7D2371211736B24EACE1CAAE0DBE632CC63F2F979FDDF8306F93EE807F45`,
11 743 bytes, matching `selfhost/golden/win64/manifest.txt`.

**Driver and linker.** Under `__vyn_linux__`: `access`/`getcwd` replace
`_access`/`_getcwd`; path separators are `/`; `open`/`dup`/`dup2`/`close`
and `mkstemps` replace the `_open`/`_dup`.../`_tempnam` family for IR capture
and temp files; runtime lookup is `rt.o`; output executables have no `.exe`;
`popen`/`pclose`/`strcmp` replace `_popen`/`_pclose`; the linker probe is
`command -v clang++`; temp link objects are `.o`; `system()` is called
unquoted and LLVM tokens are passed through directly as linker flags.  Every
Linux link passes `-no-pie` (Vyn objects carry non-PIC relocations), mirrors
`selfhost/build.sh`'s `-L<libdir> [-Wl,-rpath,<libdir>] <--libs x86>
<--system-libs>` sequence, and adds `-lm` for user programs.  `Linker` gained
`set_platform`, `add_flag`, `same_text` and small helpers so no new `unsafe`
block was added.

**Harness and seed.** `selfhost/build.sh` prepends `-no-pie` to the harness
link line.  The Linux seed `selfhost/bootstrap/linux/vyn-stage0` (1 394 320
bytes, SHA-256
`7b404c64462af46a42f978c930b019e3b67e2accb5f177048acf265f062e1972`) was built
from the M2 Windows stage 1: all 23 compiler/runtime modules were
cross-compiled to ELF `.o` with `-c --platform linux-x64`, then linked in WSL
(Debian, LLVM 21) with `clang++ -no-pie`.  `selfhost/build.sh --self-link` in
WSL then gave stage1 == stage2 == self-link with the same SHA.

**Measurements.**

- Windows bootstrap `-SelfLink`: **BOOTSTRAP PASS**, stage1/stage2/self-link
  identical SHA `D95DF5A5B96B96F50493FD95DBA32B27CA71C1534D8D77B786AAA54BC7D40683`,
  27 378 688 bytes.
- Linux `selfhost/build.sh --self-link` (WSL): **BOOTSTRAP PASS**, identical
  SHA `7B404C64462AF46A42F978C930B019E3B67E2ACCB5F177048ACF265F062E1972`,
  1 394 320 bytes.
- Linux smoke: compile + link + run hello/`io::println`, float
  `2.0`/`1.5`/`1.0e+020`, `io::read_line` newline and EOF paths, exit 0.
- `o6b_m1.ps1`: **PASS constants=40 structs=11
  triple=x86_64-unknown-linux-gnu elf=ok win64_default=ok**; `o6a_abi.ps1`
  **PASS 87/87**; `o6a_interop.ps1` **PASS 13/13**.
- `o0_audit.ps1 -Check`: OK, `unsafe` **1 951** (std 76 / selfhost 1 875),
  reasoned **128/1 951**, coverage **56.79 %** (`logical=45036`,
  `unsafe_lines=19459`, `unverified_lines=1063`), negative corpus unchanged.
- `golden/win64` (stage 1, no oracle): **PASS** - **1 195 fixture / 14 143
  check / 0 lỗi** (no golden record changed).
- `check_repro.ps1`: **REPRO PASS** - 91 artifacts (46 object, 42 `.vym`,
  3 executable), stage1 SHA `D95DF5A5...`.
- Commits: `0ac4870` (runtime), `dc69503` (preprocessor), `46c4c5b` (cli),
  `556729d` (imports), `3f4f447` (pipeline), `ba523e5` (emitter), `d3e6d62`
  (codegen), `4014e71` (driver), `3f2bb48` (build.sh), `adde242` (Linux seed).

### M3 - Itanium mangling, LP64 layout, vtable/RTTI/thunks (2026-12-23)

M3 is a parallel Itanium/LP64 path selected by `this.platform_ == 1`; every
`platform_ == 0` (Win64) path stays byte-identical.

**HIR layout (`hir_builder.vyn`).** The Linux branch of `layout_struct` and
`layout_spec` implements the Itanium rules verified against
`clang++ -cc1 -fdump-record-layouts`: the first polymorphic base is primary at
offset 0, other bases follow in declaration order, a polymorphic class without
a polymorphic base gets its own vptr at 0, empty bases use EBO at offset 0,
base subobjects advance by `dsize` (tail padding is reused), and a POD empty
logical struct has size 1.  Packed Linux structs emit explicit `[N x i8]`
padding.  `struct_size`, `dsize`, POD detection, base offsets/subobject
offsets and `%struct.X.base = type <{...}>` all have `platform_ == 1`
branches; `mir_builder.vyn` now sizes the flattened field pool by the exact
`hflat_count` total (+8 scratch), fixing the overflow exposed by the larger
base layouts.

**Itanium mangler (`emitter.vyn`).** New `it_*` scratch/state implements
nested names, template names/arguments, substitutions, builtin mapping
(`int32_t` -> `i`, etc.), pointer/const/reference wrappers and class RTTI
names.  Verified clang candidate order: cumulative nested prefixes ->
template-name prefix -> template args -> full template-ids; pointer/const/
reference wrappers register the wrapped type after the inner type; builtins
are never substitution candidates; template arguments named types and
template-name prefixes are candidates, complete function template-ids are
not.  `const` member functions emit `K` after `N`.  Vyn cast/raw pointer
syntax rules still apply (`reinterpret_cast` inside `unsafe`).  The accepted
member-template limitation (specialization argument string match) is
documented in the fixture and gate: free `tpl_id<int32_t>` matches clang,
member `Counter::take<int32_t>` over-matches.

**Vtable, RTTI and thunks (`emitter.vyn`).** `_ZTV<class>` is a
`linkonce_odr dso_local unnamed_addr constant` comdat with an `[N x ptr]`
array per vtable group; each group starts with `[offset-to-top, @_ZTI<class>]`,
the primary group uses `null`/class typeinfo, secondary groups use
`inttoptr (i64 -<off>)` and the complete class typeinfo.  `_ZTS<class>` is a
`linkonce_odr` constant string of length `len+1` (mangled type name + NUL),
`align 1`; `_ZTI<class>` selects `__class_type_infoE` (+2) with no bases,
`__si_class_type_infoE` (+2) with one base, or `__vmi_class_type_infoE`
(+2, `i32 0`, `i32 n`, per base `@_ZTI<base>, i64 ((offset << 8) | 2)`) with
multiple bases.  Only used ABI declarations are emitted; pure slots use
`@__cxa_pure_virtual`.  Primary virtual destructors carry `[D2, D0]` slots,
D0 calls D2 then `@__vyn_free`; secondary-base overriding destructors emit
`_ZThn<pos>_<class>D1Ev` (body calls D2) and `_ZThn<pos>_<class>D0Ev`
(body calls D0), and other secondary overrides emit `_ZThn<pos>` thunks with
`getelementptr i8, ptr %arg0, i64 <adjust>` where
`adjust = subobject_offset(derived, receiver) - group_offset`.

**Fixtures and gate.** `selfhost/abi/o6b_m3_layout.vyn` + `_ref.cpp` cover
31 classes / 62 folded layout constants (including multiple inheritance and
`DtorC : DtorA, DtorB`); `o6b_m3_mangle.vyn` + `_ref.cpp` cover 17 required
Itanium symbols; `o6b_m3_interop_vyn.vyn` + `_cpp.cpp` exercise the
Linux-compiled C++ side calling the Vyn `std::vector`-equivalent layout
without a wrapper, virtual dispatch through the Itanium vtable, and the
secondary-base thunk (20 expected lines).  `selfhost/o6b_m3.ps1` compares Vyn
IR with clang's Linux IR/record layouts (constants, semantic fields/offsets/
sizes, normalized `_ZTV`/`_ZTI`/`_ZTS` globals, `_ZThn` names/D1/D0 bodies),
mangling symbol sets modulo the documented allowed diffs, and runs the
interop test via WSL.  PASS:
`layout_constants=62 structs=29 globals=61 thunks=3 mangle=17 interop_lines=20
triple=x86_64-unknown-linux-gnu`.

**Measurements.**

- Windows bootstrap/repro (`check_repro.ps1`): **REPRO PASS** - 91 artifacts
  (46 object, 42 `.vym`, 3 executable), both source trees, stage1/stage2/
  self-link identical SHA
  `DA31012C212397FF8981CFD8CEC70573C65CE9233A2F229DD1160349E7092623`,
  27 451 392 bytes.
- Linux `selfhost/build.sh --self-link` (WSL, from checked-in seed):
  **BOOTSTRAP PASS**, stage1 == stage2 == self-link SHA
  `232CA4EFE98DE08D9077B4361F2C935109D11FBD5AF5ACDC8B95EB17852A647B`,
  1 463 024 bytes; seed
  `selfhost/bootstrap/linux/vyn-stage0` refreshed to that stage 1
  (`232CA4EF...`).
- `golden/win64`: **PASS 1 195 fixture / 14 143 check / 0 l?i** (no record
  changed); `o6a_abi.ps1` **PASS 87/87**; `o6a_interop.ps1` **PASS 13/13**;
  `o6b_m1.ps1` **PASS 40/11/...**; Windows `rt.obj` unchanged SHA-256
  `DAFD7D2371211736B24EACE1CAAE0DBE632CC63F2F979FDDF8306F93EE807F45`
  (11 743 B).
- `o0_audit.ps1 -Check`: **OK**, `unsafe` **2 035** (std 76 / selfhost 1 959),
  reasoned **128/2 035**, coverage **57.56 %** (`logical=47824`,
  `unsafe_lines=20295`, `unverified_lines=1063`), std 45.16 %, selfhost
  58.00 %; negative corpus unchanged (6/12 accepted, 0 rejected-wrong).
- Commits: `5931ee2` (HIR layout), `c7faa2a` (MIR field pool), `389a3b0`
  (emitter Itanium ABI), `b774abb` (layout Vyn fixture), `32dda8e` (layout
  C++ reference), `6b1e05d` (mangle Vyn fixture), `3b9a162` (mangle C++
  reference), `7fb7442` (interop Vyn), `8fc0951` (interop C++), `f098b86`
  (interop expected), `7bfa9d8` (M3 gate), `4baf6a5` (Linux seed), `e5b6598`
  (audit rebaseline).

### M4 - Bash golden freeze/update and `selfhost/golden/linux/` (2026-12-23)

`selfhost/freeze_golden.sh` and `selfhost/update_golden.sh` are the Bash ports
of `freeze_golden.ps1` and `update_golden.ps1` (same record format,
normalisation, manifest and provenance semantics).  Both use Bash worker pools
(max parallel 5) and embedded Python 3 stdlib helpers to decode/merge the
length-prefixed binary records; `check_golden.sh` already requires `python3`.

**`freeze_golden.sh`.** The default target is `selfhost/golden/linux/`; it
refuses a target with a manifest for another platform or a non-empty directory
without a manifest.  `--oracle <vyn_selfhost>` accepts a Linux stage as the
behaviour generator, and `--runtime`, `--vym-dir`, `--linker`, `--parallel`
and `--filter` are supported.  Linux conventions are `out.o`, `app`, `rt.o`
and no `.exe`; `<RT>`/`<CLANG>` normalisation matches `check_golden.sh`
(`rt_used` path variants only).  Workers record exit status explicitly; a
missing/invalid status fails the freeze instead of silently defaulting.

**`update_golden.sh`.** Selection is append-only for `corpus.txt`; a new
fixture must run in all modes.  All modes (`lex`, `tokens`, `ast`, `hir`,
`mir`, `llvm`, `c`, `o`, `run`, `link`) are supported.  Link mode runs the
executable twice to detect nondeterminism.  Records, object/preprocessor TSV,
exceptions/nondet lists and manifest provenance (`updated`/`updated_reason`/
`provenance`) are merged; a second run with no changes reports `no golden
changes` and leaves files byte-identical.  `--dry-run`, `--modes`,
`--max-report`, `--temp-root`, `--runtime`, `--vym-dir`, `--linker` and the
`--filter` alias for `--fixture` are supported (defaults: `--golden
selfhost/golden`, `--modes` all, `--max-report 20`).  Exit codes `< 0` or
`>= 124` are treated as driver crashes for dump/compile/link/run.  The reason
regex remains `^(H10\.[0-9]+|I[0-9]+[a-z]?|O[0-9]+(?:\.[0-9]+)?[a-z]?)$`
(so `O6b.4` is rejected; `O6.4` is accepted as a test reason).

**Linux golden tree.** `selfhost/golden/linux/` was frozen from the Linux
stage 1 (`vyn_selfhost`, SHA-256
`232CA4EFE98DE08D9077B4361F2C935109D11FBD5AF5ACDC8B95EB17852A647B`, the pinned
Linux seed) with `rt.o` SHA-256
`89D366E41A15E4532E551919EB983F28D847DB82EBAEDCEE5820505E9D8122BA` (13 744
bytes) and the `std-vym` interfaces built from `std/*.vyn`.  The on-disk corpus
now has **1 211 fixtures** (16 newer than the Win64 baseline), **24**
interpreter fixtures, **322** link fixtures, **0** nondet fixtures and no
exceptions.  The manifest has `format=1`, `platform=linux`,
`oracle_sha256=232CA4EF...`, `runtime_sha256=89D366E4...`,
`runtime_size=13744`; the tree is 20 files / 5 357 087 bytes.  `golden/win64`
is untouched (**1 195 fixtures / 14 143 checks**).

**Measurements.**

- Full `freeze_golden.sh` (WSL, Linux stage 1 + runtime + std-vym):
  **GOLDEN FROZEN**, 1 211 fixtures.  Filtered smoke tests passed for
  `01_return_const.vyn` (1 fixture, 14 checks with non-run modes) and
  `01_*` (42 fixtures, 467 checks); `update_golden.sh` dry-run on the 1
  fixture tree reported no changes, a perturbed AST record was rewritten with
  provenance `expected:O6.4` and the repeat run was idempotent, and
  `check_golden.sh` passed the updated section.
- Full `check_golden.sh` on `selfhost/golden/linux/`: **PASS — 1 211
  fixtures / 14 327 checks / 0 failures** (segfault stderr comes from
  intentionally crashing link-test executables and is recorded in the golden
  data).
- Linux `selfhost/build.sh --temp-root /tmp/o6b_m4_build --golden` (WSL,
  bootstrap from the checked-in seed): **BOOTSTRAP PASS** — stage 1 == stage 2
  SHA `3B4B64274C7F2FD14E3E82041AD0EE07E6C1A6CB82560EDB73113FAEA21E50D0` (the
  git stamp is current HEAD `8a2d2539343c`), golden parity **PASS 1 211
  fixtures / 14 327 checks / 0 failures**.
- Win64 regressions after M4: `golden/win64` **PASS 1 195 fixtures / 14 143
  checks / 0 failures**; `o6a_abi.ps1` **PASS 87/87**; `o6a_interop.ps1`
  **PASS 13/13**; `o6b_m1.ps1` **PASS constants=40 structs=11
  triple=x86_64-unknown-linux-gnu elf=ok win64_default=ok**; `o6b_m3.ps1`
  **PASS layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
  interop_lines=20**; `o0_audit.ps1 -Check` **OK** (coverage **57.56 %**,
  `logical=47824`, `unsafe_lines=20295`, `unverified_lines=1063`, std 45.16 %,
  selfhost 58.00 %, negative corpus 12 listed / 6 accepted / 6 rejected /
  0 rejected-wrong); Windows `rt.obj` SHA-256
  `DAFD7D2371211736B24EACE1CAAE0DBE632CC63F2F979FDDF8306F93EE807F45`
  (11 743 B); `check_repro.ps1` **REPRO PASS** — 91 artifacts (46 object,
  42 `.vym`, 3 executable), stage1/stage2/self-link identical SHA
  `DB75A9CA476572003FC35C8AE3FFF70011DE668263C81E066991200E85A88C19`
  (27 451 392 bytes), RT `rt.obj` identical.
- Commits: `5647729` (`freeze_golden.sh`), `24426c0` (`update_golden.sh`),
  `b498b99` (`selfhost/golden/linux/`).

### O6b closure and remaining non-blocking gaps

O6b acceptance is now met: the Linux-compiled C++ interop fixture calls the
Vyn `std::vector`-equivalent layout, dispatches virtually through the Itanium
vtable and exercises the secondary-base thunk (20/20 lines via
`o6b_m3.ps1`); the Linux ABI fixture matches clang's Linux layouts (62
constants / 29 structs / 61 globals / 3 thunks / 17 mangled symbols); the
golden checker passes on `selfhost/golden/linux/` keyed `platform=linux`
(1 211 fixtures / 14 327 checks / 0 failures) while O6a's Win64 golden stays
untouched (1 195 fixtures / 14 143 checks / 0 failures); and the Win64
reproducibility gate is still **REPRO PASS**.

Non-blocking notes: M1 layout scope stopped at LP64 primitives and
non-inherited/non-polymorphic aggregates; M3 covers base/vptr layout, EBO,
tail padding, Itanium mangling, vtable/RTTI/thunks and Linux C++ interop.
`long double` was not needed for the M3 fixtures (fixed-width `std/` ABI
types only).  The known member-template Clang candidate difference remains
documented in the M3 fixture/gate.
