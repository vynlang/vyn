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
| size | 27 453 952 bytes |
| SHA-256 | `92122FE9437F5C214A8A841C9B48578BA46C2B6F8A0BC5C8A948C31BC6CFBDBD` |
| built from | the A1 (S-F1) sources — working tree on top of `7c23ec5`; older seeds compute `sizeof` from import order (an imported `Arena`/`string` field can be 0 B), so the layout fix must reach the first generation |
| built by | `selfhost/build.ps1 -SelfLink` with a transitional A1 stage-0 compiler (previous seed `DBF69163…`); stage 1, stage 2 and self-link agreed |
| runtime | `rt.obj` from `std/rt.vyn` (H9.1), linked statically |
| linker | `clang++` + `llvm-config --libs x86` + `--system-libs`, `-Wl,/Brepro` |

The seed's `--version` reports `7c23ec584d0e`, the parent commit it was built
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
format).  It is an ELF x86-64 executable built from the A2 (L-F1/L-F2, SysV
x86-64 struct-by-value ABI) sources on top of A1 (S-F1) and `7c23ec5` (Itanium
mangling, LP64 polymorphic layout, vtable/RTTI/thunks): the A1 seed was used by
`selfhost/build.sh` in Debian WSL (LLVM 21) to build a transitional A2 stage 1;
that stage 1 built this stage 2, which was copied here and the same harness
reproduces its SHA (stage 1 == stage 2).

| | |
|---|---|
| size | 1 735 112 bytes |
| SHA-256 | `abbb3971cd9006caeb5909b373ab9a182b75091512eef54e9ddc1b8825ba62df` |
| built from | the A2 (L-F1/L-F2) sources on top of A1 (S-F1) and `7c23ec5` (SysV x86-64 struct ABI on Linux) |
| built by | `selfhost/build.sh` in WSL (Debian, LLVM 21) from a transitional A2 stage 1; stage 1 == stage 2 |
| runtime | `rt.o` from `std/rt.vyn` (Linux branch: `write`/`gcvt`/`memmove`/`strchr`/`getchar`), linked statically |
| linker | `clang++ -no-pie` + `llvm-config --libs x86` + `--system-libs`, shared LLVM with `-Wl,-rpath,<libdir>`, `-lm` |

The checked-in Windows `vyn-stage0.exe` is a PE binary and is not accepted on
Linux; `selfhost/build.sh` fails immediately with an explicit message naming
the missing path when the Linux seed is absent, so a Linux run can never
silently use the Windows seed.  The seed's `--version` reports `7c23ec584d0e`.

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
  `selfhost/golden/linux/`.  That tree is checked in (1 211 fixtures,
  `platform=linux`, 14 327 checks passing); the checker fails clearly when the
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
vyn 0.7.0 (<short git hash>)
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