# I_NOTES — the `I` packages (0.7 language completion)

Running notes for the `I` series in [PLAN.md](../PLAN.md).  One section per
package.  Every number below names the command that produced it, and nothing
here changes the language.

## I2 — measure before migrating

`I2` adds two self-host-only flags and a corpus runner.  They are not in
`--help` and `dump()` does not print them, so the CLI smoke baseline is
unchanged; with both flags off the compiler behaves exactly as before (the
golden gate covers the default path).

### Flags

| flag | what it does |
| --- | --- |
| `--audit-unsafe` | Treat every `unsafe` block as if it were `unverified`: the four borrow/lifetime checks (`check_borrow`, `check_assign_borrow`, `check_return`, `check_ref_binding`) and the bookkeeping `register_borrower` that `unsafe` skips today actually run, and every message they would print is recorded instead.  A rejected borrow returns false, so nothing is registered.  Also records each granted raw-op (`require_unsafe`) and each suppressed bounds check.  The move check (`C1`) also runs, which `unverified` keeps, so an audited file can fail where the plain compile passes. |
| `--audit-mir-after-hir-error` | Do not stop when the HIR build fails; run the MIR builder on the rejected unit and record every MIR move guard that fires.  The exit code is unchanged, but stderr gains the MIR diagnostics the HIR run never printed.  By construction this run only sees units HIR rejected; it cannot say anything about units HIR accepted. |

Both print one line per site on **stderr**.  With `--audit-mir-after-hir-error`
stderr also carries the MIR diagnostics themselves (the HIR run never printed
them), not just `audit:` lines — the runner tells them apart by the prefix.

```
audit: <file>:<line>:<col> | <class> | <entry point> | <what>
```

`<class>` is the label from [spec/ownership.md](../spec/ownership.md) §7: `A`
(raw-op privilege), `B1` (a borrow/lifetime message), `B2` (borrow
bookkeeping), `C1` (MIR move guard), `C2` (bounds-check suppression).  A site
that carries more than one class repeats the column (`A,B1`).  The entry point
is `main`: the flags live on the `vyn` CLI, and the `cgdrive`/`mirdrive`
drivers do not arm them.

Under `--audit-unsafe` the borrow bookkeeping runs for real: a rejected borrow
still returns false, so it is not registered, while an accepted one is —
`register_borrower` keeps its `ar_` append.  `I3` suppresses only the message,
not the state, so this matches what `unverified` must leave behind (spec §7.1
B2 = runs).  A file that would fail *outside* an `unsafe` block still fails:
the audit records the extra messages before the run aborts.  `check_borrow`
adds a zeroed `BorrowState` entry (`mir_builder.vyn:1294`) before it decides to
reject, so a rejected borrow can leave an empty entry behind; harmless for the
counts, and the same will be true in `I3`.

### Running it

```
powershell -NoProfile -File selfhost/build.ps1 -Stage1File $env:TEMP\stage1.txt
$driver = (Get-Content -Raw $env:TEMP\stage1.txt).Trim()
powershell -NoProfile -File selfhost/audit_unsafe.ps1 -Driver $driver
powershell -NoProfile -File selfhost/audit_unsafe.ps1 -Driver $driver -MirAfterHir
$run = Split-Path (Split-Path $driver -Parent) -Parent
$vym = Split-Path $driver -Parent
$std = Join-Path $run "std-vym"   # built by `build.ps1 -Golden`
powershell -NoProfile -File selfhost/audit_unsafe.ps1 -Driver $driver -IvmDir $std
powershell -NoProfile -File selfhost/audit_unsafe.ps1 -Driver $driver -Corpus selfhost -Exclude corpus -IvmDir $vym
powershell -NoProfile -File selfhost/audit_unsafe.ps1 -Driver $driver -Corpus std -IvmDir $vym
```

`$std` only exists when the build ran with `-Golden`; a plain build does not
create it, and the three fixtures that import `math`/`unique_ptr`/`vector` then
fail (extra `diagnostics`, fewer `A` sites).

The runner prints one line per site sorted by path, then a summary
`mode=... sites=... files=... failed=... diagnostics=... errors=... crashed=... A=... B1=... B2=... C1=... C2=...`.
`failed` counts every non-zero exit; `diagnostics` only exit 1 (a rejected
unit); `errors` exit 2/3, which are the driver's own usage/IO errors (`bad -I`
or `-o` path, fall-through paths in `app/main.vyn`); `crashed` anything else,
i.e. a real crash.  The corpus is a diagnostic corpus, so `diagnostics` is
expected to stay well above zero — the baseline below is `failed=384
diagnostics=384 errors=0 crashed=0`.

The runner exits non-zero when it saw no input, no audit line, or only
failures (a driver that does not know the flag, or an empty corpus, must not
look like a clean run); `-AllowEmpty` turns those three checks off.  A crash or
a driver error always fails, even under `-AllowEmpty`.  The script pins
`TEMP`/`TMP` to its own directory for the run (the driver writes temp `.ll`
files through `_tempnam`), so two audits can run concurrently without
inflating the failure counters; builds need the same isolation, which
`build.ps1` already does.

`-IvmDir` adds the prebuilt std interfaces when a fixture imports `math`,
`unique_ptr`, or `vector`.  Build that directory with the same stage 1 that will
run the audit (`build.ps1 -Golden` builds a fresh one) and check that the `.vym`
files are non-empty: a stale stub makes those fixtures fail, which shows up as
a higher `diagnostics` count and fewer `A` sites.  The same directory feeds the
golden `link` mode, where a stale object is worse: a 306-byte `math.obj` passes
`lex`..`o` and makes `codegen/247_std_math.vyn` fail at `link` with unresolved
`math::abs` symbols.

### Measured (stage 1, 1116 corpus fixtures)

| class | sites |
| --- | --- |
| `A` — raw op granted | 317 |
| `B1` — borrow/lifetime message | 7 |
| `B2` — bookkeeping skipped | 2 |
| `C1` — MIR move guard | 0 |
| `C2` — bounds check suppressed | 4 |
| total | 328 |

That run is `failed=384 diagnostics=384 errors=0 crashed=0`: 384 of the 1116
fixtures are rejected by design, none crash.  Keep the line as the baseline to
diff future runs against.

`A` by operation: raw pointer variable declaration 120, C-style cast 71,
pointer dereference 38, address-of `&` 38, `nullptr` 23, pointer arithmetic 10,
`reinterpret_cast` 7, `const_cast` 4, pointer indexing 4, pointer
increment/decrement 2.  Sums to 317 sites, one note each; two of them are the
`A,B1` rows below, which is why the per-class counts add up to 330.

`B1` — the sites where a borrow/lifetime diagnostic fires inside the block,
i.e. what `unverified` will suppress.  They do not fail the program (the
message is suppressed and the borrow is not registered); they are the measure
of how much the escape hides.

- `codegen/168_ptr_arg.vyn:8:13` (`A,B1`) — second mutable reference
- `codegen/248_std_unique_ptr.vyn:65:13` — returning a reference to a local
- `hir/type/53_ptr_compare.vyn:6:20` (`A,B1`) — second mutable reference
- `mir/lifetime/90c_unsafe_borrow.vyn:5:9` — second mutable reference
- `mir/lifetime/90d_unsafe_return.vyn:4:9` — returning a reference to a local
- `mir/lifetime/h10_H19_unsafe_escape.vyn:11:9` — second mutable reference
- `mir/lifetime/h10_H19_unsafe_escape.vyn:12:9` — assignment to a mutably borrowed variable

The `248` row is a template instantiation: the fixture is 23 lines long, and
`65:13` is `return p;` in `std/unique_ptr.vyn`'s `T* release()`, reported under
the name of the file that instantiates it.  `T*` is a pointer value, not a
reference, so the message is conservative rather than a debt (the same shape
as the four `returning a reference to a local` rows in the compiler table
below).  That leaves **6** practical `B1` sites in the corpus.

`B2` — two sites: `mir/lifetime/90c_unsafe_borrow.vyn:4:9` and
`mir/lifetime/h10_H19_unsafe_escape.vyn:10:9`.  The label counts
`register_borrower` only; the state writes inside `check_borrow`
(`mir_builder.vyn:1300-1357`) are bookkeeping too, so `B2=0` in the compiler
table means "no registered borrow", not "no bookkeeping".

`C2` — four suppressed bounds checks: `codegen/26_array_unsafe.vyn:4:10` and
`mir/cfg/05_assign_array_element.vyn:6:12`, `7:12`, `7:21`.

`C1` is zero **inside** `unsafe` on the corpus, but that is "no site yet", not
"the guard is dead code".  The guard is a second, real check:

- HIR checks move unconditionally, including inside `unsafe`:
  `int32 x = 1; unsafe { move(x); int32 y = x; }` fails at `5:19` before MIR.
  So the MIR branch that records `C1` for a *textual* use inside the block is
  shadowed in practice.
- HIR builds the `for` increment **before** the body (`hir_builder.vyn:5260`
  vs `:5267`), so it sees `i` as still live and never revisits it after the
  body's move.  Replace the last line of
  `hir/move/39_for_var_out_of_scope.vyn` with `int32 y = 0;`: the `--hir` run
  prints the complete tree and only then fails at `3:34: use of moved-out
  variable 'i'` — the MIR guard is the only catcher.
- MIR does not track or report inside `unsafe` (`mir_builder.vyn:2149`,
  `:2411`, and `mark_moved_out` at `:2436` share the `unsafe_depth_ == 0`
  test), so this compiles today:

  ```vyn
  void f() {
      int32 i = 0;
      for (i = 0; i < 3; i = i + 1) { unsafe { move(i); } }
  }
  ```

  and under `--audit-unsafe` it fails at `3:28`.  `unverified` keeps `C1`, so
  migration **tightens** this corner; `I3b` keeps both guards and records the
  change.

The second flag only exercises MIR on units HIR rejected, so it cannot speak
about accepted units: 29 `C1` lines on **26** fixtures, three of which hit
twice (`hir/move/09_move_twice.vyn`, `18_assign_rhs_is_checked.vyn`,
`52_move_for_var_in_body.vyn`), and all 26 already carry a HIR diagnostic.  It
is a control, not evidence about units HIR accepts.

### C2 pin

The pin already exists and is frozen: `codegen/26_array_unsafe.vyn` has a
`llvm` record in `selfhost/golden/dump/llvm.txt`.  Re-measured with the stage 1
build: the `unsafe` version emits `getelementptr` + `store` and no bounds
check; the same source with `unsafe` removed emits `icmp uge i64 %tmp.1, 3` and
`call void @__vyn_panic`.  No new fixture and no golden change were needed for
`I2`.

### Gate (this branch)

`build.ps1` (default args) at `a4b8925`: BOOTSTRAP PASS, stage1 == stage2,
`SHA DE54CF9860F2F9B4B3CEE168214C06760978F7AAB038D63FA5C819B36994E054`
(27,225,600 bytes); `-SelfLink` matched at `39662a0`, `f7ac468` and `a4b8925` (same SHA each time).  The SHA
is **not** a hash of the sources:
`build.ps1` stamps the checkout's short git hash into the generated
`selfhost/app/buildinfo.vyn` (`build.ps1:148-164`), so it changes with every commit, even a
doc-only one — compare builds only at the same commit.  The reproducibility
evidence is therefore pinned per commit: two builds at `39662a0` in separate
temp roots gave the same `326AC159…` (and that build's `-SelfLink` matched),
while `f7ac468` gives `408DE358…` and `a4b8925` gives `DE54CF98…` at the same
byte size.

Golden: `build.ps1 -Golden` at `c5b0660` → `GOLDEN CHECK PASS (1114 fixtures)`,
`13155 checks, failures: 0`.  Every later commit on this branch touches only
`.md`/`.ps1` (`git diff --name-only 9838acc..HEAD -- '*.vyn'` is empty).

Audit baselines with the same driver: corpus 328 sites / `failed=384`,
mirror 29 / `failed=384`, selfhost 5558 / 0, std 179 / 2 — `errors=0`,
`crashed=0` in all four.

### The compiler's own sources

The corpus is a diagnostic corpus; the 0.7.0 migration wave is the compiler
itself.  Two runs, summed (the runner takes one `-Corpus` at a time):

```
-Corpus selfhost -Exclude corpus -IvmDir (Split-Path $driver -Parent)  -> 5558 sites, 31 files
-Corpus std -IvmDir (Split-Path $driver -Parent)                       ->  179 sites, 13 files (11 compile)
```

The `-IvmDir` must be the directory that holds the compiler's own `.vym`
modules (the stage 1 output directory).  `io` also resolves through the
`<cwd>/std/io.vym` fallback (`imports.vyn:221-243`), so without the stage 1
directory a module that imports `io` only still compiles; the rest fail and the
table collapses to 472 sites / 25 diagnostics instead of 5558 / 0.

| class | sites |
| --- | --- |
| `A` | 5617 |
| `B1` | 102 |
| `B2` | 0 |
| `C1` | 0 |
| `C2` | 30 |
| total | 5737 |

The class counts sum to 5749 because 12 sites carry both `A` and `B1`;
`5737` is the number of distinct sites.  `diagnostics=2`: `std/alloc.vyn`
(`C-style type ... requires #pragma vyn cnumber` at `19:30` and friends) and
`std/start.vyn` (`21:8: expected a declaration after export`) do not parse, so
42 of the 44 files contribute; their sites are missing from the table.

The 102 `B1` sites are where the borrow checker will still look once those
blocks become `unverified` (the message is suppressed, so the program still
compiles): 78 `returned reference has unknown lifetime`, 12 `second mutable
reference` from `&<local>` out-parameters, 8 `assignment to a mutably borrowed
variable`, and 4 `returning a reference to a local variable`.  The last four
are pointer returns (`char*` at `module_io.vyn:438`, `:672`, `:692`, `AType*`
at `hir_builder.vyn:8332`),
the same conservative shape as the `248` corpus row, so the practical count is
**98**.  Converting `unsafe` to `unverified` in the compiler does not change
its behaviour, but it does declare 98 places where the borrow checker is off on
purpose.

### Limits

- The audit records the *site*, not the path that reached it; the runner groups
  repeated reports of one site into a single row, so a loop that trips the
  same check twice still counts once.
- `A` counts grants, not operations: one `unsafe` block with ten dereferences
  produces ten `A` rows, one per source position.
- The `entry point` column is `main` for every row today (see above).
- `check_store` is not audited: it is bypassed inside `unsafe` on purpose, and
  the shape that reaches it is the interpreter's `&<local>` out-parameter store
  (`mir/interpreter.vyn`), a known `I3b` debt rather than a fifth `B1`
  diagnostic.
- `<file>:<line>` is the compilation unit's name, not the definition site: a
  template instantiated from `std/unique_ptr.vyn` reports its line number under
  the importing fixture (the `248` row).  Read it as "the unit being compiled
  at that line", not as a line of that file.
- Audit runs mutate borrow state where `unsafe` would not (`check_borrow` runs
  and sets `has_mutable`/`shared_count`; a temporary `&<ident>` is counted but
  not registered, `mir_builder.vyn:2211-2217`), so a site outside the block can
  be rejected only because of the audit.  The 42-file result is a measurement,
  not a proof that migration is behaviour-preserving; spec §7.3 has the trap.
- `--audit-mir-after-hir-error` keeps the pipeline alive after a rejected HIR,
  so `--hir` combined with it dumps a broken tree; do not pair them.
- Under `--audit-unsafe` the move check runs everywhere, including inside the
  block, and records `C1` without rejecting; `unverified` will reject.  A
  recorded `C1` inside `unsafe` is therefore a migration failure, not a
  suppression site.
