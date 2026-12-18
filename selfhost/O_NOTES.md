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

## O1 — Prometheus: the arena (not started)

Nothing measured yet.  The head of the queue is in §O0 above: the five largest
blocks are all N1.
