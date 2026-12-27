# L1 — Loki proposed-upstream pack on Vyn 0.7.1

Evaluation of the frozen Loki M7 fixture pack
[`D:/project/vyn/fixtures/proposed-upstream/`](../../../vyn/fixtures/proposed-upstream/) against the 0.7.1 selfhost
driver. The pack itself was **not modified**. The 56 `.vyn` files, the
manifest and `FREEZE.sha256` live read-only outside this repo; execution
used copies under the workspace temp directory.

## Freeze and inputs

- `FREEZE.sha256` verified in WSL: **58/58 OK** (56 fixtures + `manifest.tsv`
  + `README.md`).
- Pack shape from `manifest.tsv`: **56 fixtures / 28 delta IDs** (one `ok`
  and one `bad` per delta).
  - `ok`: 28 (24 checker, 3 runtime, 1 lowering).
  - `reject`: 28 (24 checker, 3 runtime, 1 lowering).
- Driver: 0.7.1 stage1 Win64 `vyn_selfhost.exe` (SHA `558F7C67…`,
  27 497 984 B), with `-I <temp pack copy> -I <std copy with span>`.
- For each fixture:
  1. `--mir` (compile through MIR; exit 0 means accepted);
  2. when accepted, also `--llvm` and `-c -o <temp>.obj`;
  3. `--run` was checked separately on accepted fixtures (see below).
- Source of the table: `results.tsv` produced by the L1 driver run in the
  temp directory; each row records `--mir`, `--llvm`, `-c`, object
  existence and the first diagnostic line.

## Runtime

- Measured re-run: **2 238 ms total wall-clock for all 56 fixtures** (average
  **40.0 ms**/fixture, max **140 ms**), started 2026-12-27 13:06:31 +07:00 on
  the same 0.7.1 stage1 Win64 driver (full SHA-256
  `558F7C678D0A5A8CDF96BFD04B7C4DDF8C5A625F6D37452429D6D66A34A33A96`).
  This covers per fixture `--mir`, plus `--llvm` and `-c -o <temp>.obj` for
  the 6 accepted fixtures; process startup is included, `--run` is not.
  The result fields (exit codes, object existence, diagnostics) were identical
  to the first L1 run for all 56 rows.
- Slowest five: `D-M1-1_bad` 140 ms, `D-M1-2_ok` 133 ms, `D-M5-3_bad`
  128 ms, `D-M5-3_ok` 102 ms, `D-M3-5_bad` 99 ms.

## Summary

**56/56 fixtures produced a result; 0 crashes, 0 timeouts, 0 harness errors.**
All exits were 0 or 1.

| Expect / stage | Fixtures | Accepted | Rejected |
|---|---:|---:|---:|
| ok / checker | 24 | 2 | 22 |
| ok / runtime | 3 | 1 | 2 |
| ok / lowering | 1 | 0 | 1 |
| **ok total** | **28** | **3** | **25** |
| reject / checker | 24 | 2 | 22 |
| reject / runtime | 3 | 1 | 2 |
| reject / lowering | 1 | 0 | 1 |
| **reject total** | **28** | **3** | **25** |
| **all** | **56** | **6** | **50** |

- **Accepted (6):** `D-M1-2_ok`, `D-M3-5_ok`, `D-M5-3_ok` (expected ok),
  and `D-M2-1_bad`, `D-M3-5_bad`, `D-M5-3_bad` (expected reject).
  All 6 exited 0 for `--mir`, `--llvm` and `-c`, and produced an object
  file.
- **Rejected (50):** every rejection is a 0.7.1 diagnostic. **None of the
  Loki `Lxxxx` codes, `LOKI-TRAP` messages, or `UnsupportedFeature`
  lowering errors exist in 0.7.1**, so a rejection is not a pass on the
  fixture's expected error code; it is recorded as a 0.7.1 result.

### Expected-reject fixtures that 0.7.1 accepts

| Fixture | Stage / expected | Observation |
|---|---|---|
| `D-M2-1_bad.vyn` | checker, `L0101` | accepted; **missing checker rejection** on 0.7.1 |
| `D-M3-5_bad.vyn` | checker, `L0140` | accepted; `unverified { return x; }` still suppresses the dangling-reference rejection (missing checker rejection on 0.7.1) |
| `D-M5-3_bad.vyn` | runtime, `L0190` | accepted and compiled; runtime trap cannot be observed because the fixture has no `main` and 0.7.1 has no `L0190` runtime abort |

All 6 accepted fixtures have no `main`. `--run` reports
`VynInterpret v0.2: function 'main' not found` (checked on 4 accepted files:
`D-M1-2_ok`, `D-M3-5_ok`, `D-M5-3_ok`, `D-M5-3_bad`). The runtime-stage
`ok`/`bad` rows need a harness entry point and the proposed `L0183`/`L0190`
trap mechanism, which is not shipped in 0.7.1.

### Rejection reason groups (50 fixtures)

| 0.7.1 diagnostic | Count | Fixtures / note |
|---|---:|---|
| `undeclared identifier 'make'` | 19 | most of `D-M2-*`, `D-M3-1_*`, `D-M3-4_*`, `D-M5-4_*` |
| `expected ',' in attribute argument list` | 9 | `D-M4-1_ok`, `D-M4-2_*`, `D-M4-3_*`, `D-M4-4_*`, `D-M4-7_*` |
| `binding a reference to a temporary value (dangling reference)` | 5 | `D-M1-1_bad`, `D-M1-1_ok`, `D-M1-2_bad`, `D-M1-3_ok`, `D-M3-2_bad` |
| `expected field or method declaration in struct body` | 4 | `D-M4-5_*`, `D-M4-6_*` |
| `undeclared identifier 'use'` | 3 | `D-M3-2_ok`, `D-M5-2_bad`, `D-M5-2_ok` |
| `undeclared identifier 'v8'` | 2 | `D-M1-4_*` |
| `unknown Vyn attribute 'vyn::outlives' in this position` | 2 | `D-M3-3_*` |
| `expected ';' after expression` | 2 | `D-M5-1_*` |
| `returning a reference to a local variable (dangling reference)` | 1 | `D-M1-3_bad` |
| `unknown Vyn attribute 'vyn::requires' in this position` | 1 | `D-M4-1_bad` |
| `undeclared identifier 'unknown_fn'` | 1 | `D-M5-5_bad` |
| `expected field or method name` | 1 | `D-M5-5_ok` |
| **total** | **50** | |

Interpretation: the pack is built from the proposed M1–M5 delta (place paths,
contracts, reference lowering, etc.) and includes proposed syntax/builtins
(`[[vyn::...]]`, `drop`, `make`, `use`, `v8`). 0.7.1 only contains the
0.7.x language/ABI work listed in `PLAN.md` (I3b, A1–A4b, I4, I5), so
most rejections are expected gaps between the proposal and 0.7.1 rather than
regressions. The two checker false-accepts and the unobservable runtime trap
are the findings to carry back to Loki.

## Per-fixture results

Columns: fixture, delta, manifest expectation / stage, expected error code,
0.7.1 result (`accepted` = `--mir` exit 0, `--llvm` exit 0 and `-c`
exit 0 with object; `rejected` = `--mir` exit 1), and first 0.7.1
diagnostic (without the path prefix).

| Fixture | Delta | Expect / stage | Expected code | 0.7.1 | ms | Diagnostic |
|---|---|---|---|---|---:|---|
| D-M1-1_bad.vyn | D-M1-1 | reject / checker | L0120 | rejected | 140 | binding a reference to a temporary value (dangling reference) |
| D-M1-1_ok.vyn | D-M1-1 | ok / checker |  | rejected | 21 | binding a reference to a temporary value (dangling reference) |
| D-M1-2_bad.vyn | D-M1-2 | reject / checker | L0120 | rejected | 29 | binding a reference to a temporary value (dangling reference) |
| D-M1-2_ok.vyn | D-M1-2 | ok / checker |  | accepted | 133 |  |
| D-M1-3_bad.vyn | D-M1-3 | reject / checker | L0140 | rejected | 19 | returning a reference to a local variable (dangling reference) |
| D-M1-3_ok.vyn | D-M1-3 | ok / checker |  | rejected | 22 | binding a reference to a temporary value (dangling reference) |
| D-M1-4_bad.vyn | D-M1-4 | reject / checker | L0150 | rejected | 24 | undeclared identifier 'v8' |
| D-M1-4_ok.vyn | D-M1-4 | ok / checker |  | rejected | 19 | undeclared identifier 'v8' |
| D-M2-1_bad.vyn | D-M2-1 | reject / checker | L0101 | accepted | 66 |  |
| D-M2-1_ok.vyn | D-M2-1 | ok / checker |  | rejected | 19 | undeclared identifier 'make' |
| D-M2-2_bad.vyn | D-M2-2 | reject / checker | L0101 | rejected | 17 | undeclared identifier 'make' |
| D-M2-2_ok.vyn | D-M2-2 | ok / checker |  | rejected | 19 | undeclared identifier 'make' |
| D-M2-3_bad.vyn | D-M2-3 | reject / checker | L0101 | rejected | 23 | undeclared identifier 'make' |
| D-M2-3_ok.vyn | D-M2-3 | ok / checker |  | rejected | 24 | undeclared identifier 'make' |
| D-M2-4_bad.vyn | D-M2-4 | reject / checker | L0101 | rejected | 20 | undeclared identifier 'make' |
| D-M2-4_ok.vyn | D-M2-4 | ok / checker |  | rejected | 18 | undeclared identifier 'make' |
| D-M2-5_bad.vyn | D-M2-5 | reject / checker | L0120 | rejected | 26 | undeclared identifier 'make' |
| D-M2-5_ok.vyn | D-M2-5 | ok / checker |  | rejected | 31 | undeclared identifier 'make' |
| D-M2-6_bad.vyn | D-M2-6 | reject / checker | L0101 | rejected | 26 | undeclared identifier 'make' |
| D-M2-6_ok.vyn | D-M2-6 | ok / checker |  | rejected | 23 | undeclared identifier 'make' |
| D-M2-7_bad.vyn | D-M2-7 | reject / checker | L0101 | rejected | 27 | undeclared identifier 'make' |
| D-M2-7_ok.vyn | D-M2-7 | ok / checker |  | rejected | 22 | undeclared identifier 'make' |
| D-M3-1_bad.vyn | D-M3-1 | reject / checker | L0120 | rejected | 34 | undeclared identifier 'make' |
| D-M3-1_ok.vyn | D-M3-1 | ok / checker |  | rejected | 92 | undeclared identifier 'make' |
| D-M3-2_bad.vyn | D-M3-2 | reject / checker | L0120 | rejected | 36 | binding a reference to a temporary value (dangling reference) |
| D-M3-2_ok.vyn | D-M3-2 | ok / checker |  | rejected | 28 | undeclared identifier 'use' |
| D-M3-3_bad.vyn | D-M3-3 | reject / checker | L0140 | rejected | 41 | unknown Vyn attribute 'vyn::outlives' in this position |
| D-M3-3_ok.vyn | D-M3-3 | ok / checker |  | rejected | 29 | unknown Vyn attribute 'vyn::outlives' in this position |
| D-M3-4_bad.vyn | D-M3-4 | reject / checker | L0120 | rejected | 21 | undeclared identifier 'make' |
| D-M3-4_ok.vyn | D-M3-4 | ok / checker |  | rejected | 27 | undeclared identifier 'make' |
| D-M3-5_bad.vyn | D-M3-5 | reject / checker | L0140 | accepted | 99 |  |
| D-M3-5_ok.vyn | D-M3-5 | ok / checker |  | accepted | 73 |  |
| D-M4-1_bad.vyn | D-M4-1 | reject / checker | L0181 | rejected | 27 | unknown Vyn attribute 'vyn::requires' in this position |
| D-M4-1_ok.vyn | D-M4-1 | ok / checker |  | rejected | 28 | expected ',' in attribute argument list |
| D-M4-2_bad.vyn | D-M4-2 | reject / checker | L0180 | rejected | 35 | expected ',' in attribute argument list |
| D-M4-2_ok.vyn | D-M4-2 | ok / checker |  | rejected | 23 | expected ',' in attribute argument list |
| D-M4-3_bad.vyn | D-M4-3 | reject / checker | L0181 | rejected | 42 | expected ',' in attribute argument list |
| D-M4-3_ok.vyn | D-M4-3 | ok / checker |  | rejected | 27 | expected ',' in attribute argument list |
| D-M4-4_bad.vyn | D-M4-4 | reject / runtime | L0183 | rejected | 36 | expected ',' in attribute argument list |
| D-M4-4_ok.vyn | D-M4-4 | ok / runtime |  | rejected | 30 | expected ',' in attribute argument list |
| D-M4-5_bad.vyn | D-M4-5 | reject / checker | L0182 | rejected | 28 | expected field or method declaration in struct body |
| D-M4-5_ok.vyn | D-M4-5 | ok / checker |  | rejected | 29 | expected field or method declaration in struct body |
| D-M4-6_bad.vyn | D-M4-6 | reject / checker | L0120 | rejected | 31 | expected field or method declaration in struct body |
| D-M4-6_ok.vyn | D-M4-6 | ok / checker |  | rejected | 26 | expected field or method declaration in struct body |
| D-M4-7_bad.vyn | D-M4-7 | reject / checker | L0181 | rejected | 29 | expected ',' in attribute argument list |
| D-M4-7_ok.vyn | D-M4-7 | ok / checker |  | rejected | 32 | expected ',' in attribute argument list |
| D-M5-1_bad.vyn | D-M5-1 | reject / checker | L0101 | rejected | 35 | expected ';' after expression |
| D-M5-1_ok.vyn | D-M5-1 | ok / checker |  | rejected | 37 | expected ';' after expression |
| D-M5-2_bad.vyn | D-M5-2 | reject / runtime | L0190 | rejected | 36 | undeclared identifier 'use' |
| D-M5-2_ok.vyn | D-M5-2 | ok / runtime |  | rejected | 37 | undeclared identifier 'use' |
| D-M5-3_bad.vyn | D-M5-3 | reject / runtime | L0190 | accepted | 128 |  |
| D-M5-3_ok.vyn | D-M5-3 | ok / runtime |  | accepted | 102 |  |
| D-M5-4_bad.vyn | D-M5-4 | reject / checker | L0101 | rejected | 30 | undeclared identifier 'make' |
| D-M5-4_ok.vyn | D-M5-4 | ok / checker |  | rejected | 30 | undeclared identifier 'make' |
| D-M5-5_bad.vyn | D-M5-5 | reject / lowering | UnsupportedFeature | rejected | 35 | undeclared identifier 'unknown_fn' |
| D-M5-5_ok.vyn | D-M5-5 | ok / lowering |  | rejected | 34 | expected field or method name |
## What this does and does not establish

- Establishes: the 0.7.1 driver accepts/rejects all 56 fixtures
  deterministically, crashes on none, and the exact 0.7.1 diagnostic for
  each of the 50 rejects.
- Does **not** establish runtime behaviour for `D-M4-4_bad`,
  `D-M5-2_bad`, `D-M5-3_bad` or lowering `UnsupportedFeature` for
  `D-M5-5_bad`: those need the Loki/upstream harness (entry point,
  `LOKI-TRAP` codes `L0183`/`L0190`, and lowering-step error channel).
- Does not change upstream corpus or golden files; the pack stays frozen and
  outside `selfhost/corpus/`.
