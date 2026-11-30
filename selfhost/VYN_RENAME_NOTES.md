# Vyn rename (Ivy → Vyn)

This note records how the repository-wide rename was performed and how to
reproduce its verification.  It is evidence for the commit, not a design
document: the language itself did not change.

## What changed

| Surface | Before | After |
| --- | --- | --- |
| CLI artefact | `ivyc` | `vyn` (one binary for compile and package commands) |
| source extension | `.ivy` | `.vyn` (`.ivy` still accepted) |
| interface extension | `.ivm` | `.vym` (`.ivm` still accepted) |
| predefined macro | `__ivy__` | `__vyn__` (`__ivy__` still defined) |
| namespace pragma | `#pragma ivy` | `#pragma vyn` (both parsed) |
| interface magic | `IVYMOD` | `VYNMOD` (`IVYMOD` still read) |
| ABI symbols | `__ivy_*` | `__vyn_*` (`__ivy_*` aliases kept, see below) |
| project | `TheIvyProject/ivy` | `vynlang/vyn` |

Repository paths were moved with `git mv`, so history follows the files.
The pre-rename archive is still reachable at
<https://github.com/TheIvyProject/ivy/tree/archive-2026-4-9>; that URL and the
identifiers inside it are intentionally *not* renamed.

## Two-generation bootstrap

The seed compiler emits the entry point and runtime symbols for every program
it compiles.  If a commit changes those emitted spellings (`ivy_main` →
`vyn_main`, `__ivy_*` → `__vyn_*`) and is then bootstrapped with the previous
seed, stage 1 (built by the old seed) and stage 2 (built by stage 1) disagree
on the *compiler's own* objects, so the fixed-point check fails by
construction.

The rename was therefore split into two generations:

1. build the rename with the pre-rename seed, keep stage 1, and do not require
   stage 1 == stage 2 for that one run;
2. promote that stage 1 to `selfhost/bootstrap/vyn-stage0.exe` and rebuild;
   now both stages emit the new spellings and the fixed point holds.

Both generations also had to keep the emitted ABI alive: `std/rt.vyn` now
defines every `__ivy_*` runtime entry as a forwarding alias of the canonical
`__vyn_*` function, and the preprocessor still defines `__ivy__`, because a
program compiled by the pinned seed calls the old spellings.

Seed after the rename:

| field | value |
| --- | --- |
| file | `selfhost/bootstrap/vyn-stage0.exe` |
| size | 27 227 136 bytes |
| SHA-256 | `89405B0DF24E9DBDD80045F633764BE14B8A9C6372DB25E0010E2CB6303D893C` |

`selfhost/bootstrap/vyn-stage0.sha256` and `selfhost/bootstrap/README.md`
carry the same digest.

## Golden baseline

The golden corpus records emitted text and object bytes.  Because the emitted
symbol names changed, every affected record was regenerated in the same
commit:

* `selfhost/update_golden.ps1 -Reason H10.5` touched 749 fixtures; 747 carry
  `provenance=<fixture>|expected:H10.5` in `golden/manifest.txt` (the two
  dropped fixtures were among the 749), and 29 records keep an older
  `expected:H10.x` provenance that still holds;
* the corpus is back to 1114 fixtures and `selfhost/check_golden.ps1` reports
  13155 checks / 0 failures across the 10 modes;
* `243_import_cpp.vyn` and `244_import_c.vyn` remain deliberately outside the
  corpus: they compile C/C++ headers through the system toolchain at link
  time, so they are not hermetic and cannot be part of a byte-exact baseline.

`update_golden.ps1` only adds or rewrites records; it never deletes stale
keys, so the records for those two excluded fixtures were removed with a
scripted parser as part of this commit.

## Compatibility kept on purpose

These spellings are *live* compatibility, not leftovers:

* `selfhost/parsing/preprocessor.vyn` — defines `__ivy__` beside `__vyn__` and
  parses `#pragma ivy` beside `#pragma vyn`.
* `selfhost/parsing/module_io.vyn` — writes `VYNMOD` interfaces and still reads
  `IVYMOD` ones.
* `selfhost/app/imports.vyn` — probes `.vym` first, then `.ivm`; `.vyn` first,
  then `.ivy`.
* `selfhost/app/cli.vyn` — accepts a `.ivy` file argument and prints the usage
  banner for `vyn`.
* `std/rt.vyn` — the `__ivy_*` → `__vyn_*` alias block described above.

Historical material keeps its original names: `OLD_PLAN*.md`, the `*_NOTES.md`
files, the archived C++ oracle references in comments (`usesIvyPrint_`, and
`CodeGen::generate`), and the archive URL.

## Reproduce

```powershell
powershell -NoProfile -File selfhost/build.ps1 -TempRoot $env:TEMP\vyn_gate -SelfLink -Golden -Stage1File $env:TEMP\vyn_gate\stage1.txt
powershell -NoProfile -File selfhost/check_golden.ps1 -Driver <stage2.exe> -VymDir <std-vym-dir>
```

The gate must print `OBJ <module> identical` / `VYM <module> identical` for
every module, `bootstrap PASS`, and `GOLDEN CHECK PASS`.
