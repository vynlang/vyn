# Stage 0 — the bootstrap seed

`vyn-stage0.exe` is a compiler built **by Vyn**, used by `selfhost/build.ps1`
to rebuild the compiler without the C++ oracle (`build\Release\vyn.exe`).

It is checked in so a fresh checkout can bootstrap with only LLVM + the MSVC
CRT/SDK installed.  The file is a fixed seed: it does not need to change when
the sources change, only when the compiler stops being able to compile the
current sources (i.e. when a new language feature is used before the seed
knows it) or when a fix must reach the first generation.

| | |
|---|---|
| size | 27 254 784 bytes |
| SHA-256 | `DBF69163F16A54A1BB4974D85D5020D5E845D5C5A436EDD71F2D7CA89336C5D6` |
| built from | the O4 (Hermes) sources — working tree on top of `41ab36d`; older seeds cannot lex `discard` or print provenance |
| built by | `selfhost/build.ps1 -SelfLink` with a transitional O4 stage-0 compiler (previous seed `B643661C…` cannot lex `discard`); stage 1 and stage 2 agreed |
| runtime | `rt.obj` from `std/rt.vyn` (H9.1), linked statically |
| linker | `clang++` + `llvm-config --libs x86` + `--system-libs`, `-Wl,/Brepro` |

The seed's `--version` reports `41ab36db7bad`, the parent commit it was built
on: a seed cannot embed the hash of the commit that adds it.

`selfhost/build.ps1` verifies the hash before using the seed
(`-SkipHashCheck` bypasses it).  `vyn-stage0.sha256` is in `sha256sum` format.

## Regenerating the seed

Build stage 1, then copy it over the seed and refresh the hash:

```powershell
powershell -NoProfile -File selfhost\app\bootstrap_smoke.ps1 `
    -TempRoot "$env:TEMP\h95" -Stage1File "$env:TEMP\h95\stage1.txt" -SelfLink
Copy-Item (Get-Content "$env:TEMP\h95\stage1.txt") selfhost\bootstrap\vyn-stage0.exe
# update vyn-stage0.sha256 (see below) and the table above
```

Because the build is deterministic (`/Brepro`), rebuilding the same sources
with the same seed reproduces the same bytes; that is what `F2` in
`selfhost/build.ps1` asserts for generations 1 and 2.

## Version stamp and reproducibility (H9.7)

`selfhost/build.ps1` generates a `buildinfo` module before compiling the
stages, so the rebuilt compiler answers:

```powershell
> .\vyn.exe --version
vyn 0.6.0 (<short git hash>)
```

The checked-in `selfhost/app/buildinfo.vyn` is the fallback (`unknown`), used
by the development harnesses.  Pass `-GitHash <hash>` when building an
archive/export that has no `.git`.

Every link in the bootstrap passes `-Wl,/Brepro`, and the driver now passes it
for user programs too, so PE timestamps and PDB paths never leak into the
bytes.  LLVM records no absolute source path in these objects (the stages are
emitted without debug info), so two checkouts at different locations produce
identical files.  `selfhost/check_repro.ps1` bootstraps two such copies and
compares every `.obj`, `.vym` and `.exe`; `.github/workflows/selfhost-repro.yml`
runs it weekly and on demand.

`build.ps1` prints the SHA-256 and size of the stage 1/2 and self-linked
executables, so a CI log or a release note can publish them next to the seed
digest above.  The digest covers the source + toolchain (the CRT/SDK libraries
are linked in), so quote it with the run ID or the LLVM/VS versions; within one
toolchain it is fully deterministic.

## Why an executable, not a source seed

A Vyn-only bootstrap needs *some* compiler to start from.  Committing the
seed makes the chain reproducible from the repository alone, with no network
download and no C++ toolchain, and lets CI (`selfhost-dogfood.yml`, H9.6) run
after `src/**` is deleted (H9.9).