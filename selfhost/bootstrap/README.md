# Stage 0 — the bootstrap seed

`vyn-stage0.exe` is a compiler built **by Vyn**, used by `selfhost/build.ps1`
on Windows to rebuild the compiler without the C++ oracle
(`build\Release\vyn.exe`).  Linux uses the separate Bash harness
`selfhost/build.sh` and expects its own seed at
`selfhost/bootstrap/linux/vyn-stage0` (see below).

It is checked in so a fresh checkout can bootstrap with only LLVM + the MSVC
CRT/SDK installed.  The file is a fixed seed: it does not need to change when
the sources change, only when the compiler stops being able to compile the
current sources (i.e. when a new language feature is used before the seed
knows it) or when a fix must reach the first generation.

| | |
|---|---|
| size | 38 928 896 bytes |
| SHA-256 | `B353B293ED19A0CC7AF546012B3A9B889146CA85F404CA8817F1D0730F2E01BE` |
| built from | the I11 (source-level C++ ABI: standard MSVC/Itanium mangling, `extern "C++"`, vtable/RTTI, two-way C++ binding) sources on top of `3e6a52e` |
| built by | `selfhost/build.ps1` with the I11 stage 1 built by the previous P1 seed (`B9C4FAAA…`); stage 1 == stage 2 and self-link agreed |
| runtime | `rt.obj` from `std/rt.vyn` (H9.1), linked statically |
| linker | `clang++` + `llvm-config --libs x86 passes` + `--system-libs`, `-Wl,/Brepro` |

The seed's `--version` reports `3e6a52ef4a07`, the parent commit it was built
on: a seed cannot embed the hash of the commit that adds it.

`selfhost/build.ps1` verifies the hash before using the seed
(`-SkipHashCheck` bypasses it).  `vyn-stage0.sha256` is in `sha256sum` format.

## Linux (O5.5 Hecate / O6b Persephone M1–M4)

`selfhost/build.sh` is the Bash port of `selfhost/build.ps1`.  It is Linux
only and runs the same chain (stage 0 seed -> stage 1 -> stage 2, F2
byte-equality, optional `--self-link` and `--golden`), writing everything
outside the repository under `--temp-root`.

The Linux seed is checked in at `selfhost/bootstrap/linux/vyn-stage0` with its
pinned digest in `selfhost/bootstrap/linux/vyn-stage0.sha256` (`sha256sum`
format).  It is an ELF x86-64 executable built from the I11 (source-level
C++ ABI: standard MSVC/Itanium mangling, `extern "C++"`, vtable/RTTI,
two-way C++ binding) sources on top of `3e6a52e`: the previous Linux seed was
used by `selfhost/build.sh` in Debian WSL (LLVM 21) to build an I11 stage 1,
which then served as `--stage0` and rebuilt itself; stage 1 == stage 2 and
the same harness reproduces its SHA.

| | |
|---|---|
| size | 1 393 032 bytes |
| SHA-256 | `43716671cb687cabb14d0a14ff52822633b034b5a7c33c56e2d90c6ccd38d4d3` |
| built from | the I11 (source-level C++ ABI) sources on top of `3e6a52e` |
| built by | `selfhost/build.sh` in WSL (Debian, LLVM 21.1.8) with the previous Linux seed (`08711bb0…`) producing an I11 stage 1, then that stage 1 as `--stage0`; stage 1 == stage 2 |
| runtime | `rt.o` from `std/rt.vyn` (Linux branch: `write`/`gcvt`/`memmove`/`strchr`/`getchar`), linked statically |
| linker | `clang++ -no-pie` + `llvm-config --libs x86 passes` + `--system-libs`, shared LLVM with `-Wl,-rpath,<libdir>`, `-lm` |

The checked-in Windows `vyn-stage0.exe` is a PE binary and is not accepted on
Linux; `selfhost/build.sh` fails immediately with an explicit message naming
the missing path when the Linux seed is absent, so a Linux run can never
silently use the Windows seed.  The seed's `--version` reports `3e6a52ef4a07`.

Linux differences from the PowerShell harness:

- objects are `.o`, the runtime is `rt.o`, executables have no extension, and
  the PE-only `-Wl,/Brepro` flag is not passed;
- `-no-pie` is passed to every link (the harness and the compiler's `-no-pie`
  link flag): Vyn objects carry non-PIC relocations, so the harness link line
  and the driver's self-link/normal link (`-no-pie` ... `-lm`) match;
- LLVM is discovered from `--llvm-root`, `$LLVM_ROOT`, the `clang++` symlink
  target, `llvm-config` / `llvm-config-<version>` on `PATH`, or
  `/usr/lib/llvm-*`; `LLVM_ROOT` and `VYN_LINKER` are exported for the
  driver;
- `--golden` builds the std interfaces with stage 1 and runs
  `selfhost/check_golden.sh` (the Bash port of `check_golden.ps1`) against
  `selfhost/golden/linux/`.  That tree is checked in (1 214 fixtures,
  `platform=linux`, 14 366 checks passing); the checker fails clearly when the
  host platform tree or its `platform=linux` manifest is missing.
  `check_golden.sh` uses `python3` (stdlib only) to decode the
  length-prefixed golden records; the harness itself is Bash + coreutils +
  `timeout`.

Linux golden maintenance uses the Bash ports `selfhost/freeze_golden.sh` and
`selfhost/update_golden.sh` (same record format, normalisation, manifest and
provenance semantics as the PowerShell scripts).  `freeze_golden.sh` defaults
to `selfhost/golden/linux/`, accepts a Linux `vyn_selfhost` stage via
`--oracle` (plus `--runtime`, `--vym-dir`, `--linker`, `--parallel`,
`--filter`) and refuses a target with a manifest for another platform or a
non-empty directory without a manifest.  `update_golden.sh` supports the same
modes as the checker, `--fixture`/`--filter`, `--modes`, `--dry-run` and
provenance updates; its reason regex is the PowerShell one (`O6.4` is
accepted, `O6b.4` is rejected).

Example (Linux, from the repository root):

```bash
selfhost/build.sh --temp-root /tmp/h95 --self-link
selfhost/build.sh --golden
selfhost/check_golden.sh --driver <stage1>/vyn_selfhost --runtime <run>/rt.o \
    --vym-dir <run>/std-vym --temp-root /tmp/h93check
selfhost/freeze_golden.sh --oracle <stage1>/vyn_selfhost \
    --runtime <run>/rt.o --vym-dir <run>/std-vym --temp-root /tmp/h93freeze
selfhost/update_golden.sh --driver <stage1>/vyn_selfhost \
    --runtime <run>/rt.o --vym-dir <run>/std-vym --fixture <name> --reason O6.4
```

To regenerate the Linux seed, take the stage 1 executable from a successful
`selfhost/build.sh --self-link` run (or the WSL link of the cross-compiled
stage 1), copy it to `selfhost/bootstrap/linux/vyn-stage0` and write its
SHA-256 to `selfhost/bootstrap/linux/vyn-stage0.sha256`.  The checked-in
`*.sh` scripts are pinned to LF by `.gitattributes`; the Linux seed path is
pinned as binary and carries mode `100755` in git.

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
vyn 0.7.1 (<short git hash>)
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