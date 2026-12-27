# Benchmarks — Vyn 0.7.2 (X1)

> **Status (0.7.2 / X1).** Measured on the committed 0.7.2 tree (I11 commit
> `be244a5`, `vyn 0.7.1 (be244a5e22aa)`) on **Win64 / MSVC ABI**. Linux x64
> (Itanium ABI) is **chưa đo**. Every number below comes from one run of
> `bench/run_bench.py` on the machine and toolchains listed here; nothing is
> estimated and no cell is filled from memory.

## 1. Environment

| Item | Value |
|---|---|
| Date | 2026-12-28 |
| Commit | `be244a5e22aa` (I11 on top of P1 `3e6a52e`) |
| OS | Windows 11 Home Single Language 10.0.26300 (build 26300), x64 |
| CPU | 12th Gen Intel Core i3-1215U, 6 cores / 8 logical, 1.20 GHz base |
| C++ compiler | clang++ 21.1.6 (`-target x86_64-pc-windows-msvc -O2 -std=c++17`) |
| Linker | MSVC `link.exe` 14.51.36248.0 (invoked by clang++) |
| MSVC (I11 gate) | `cl.exe` 19.51.36248 x64, `link.exe` 14.51.36248.0 |
| Rust | rustc 1.97.1 (8bab26f4f 2026-07-14), cargo 1.97.1; `cxx`/`cxx-build` 1.0.206 |
| Zig | 0.13.0 (`-O ReleaseFast -target x86_64-windows-msvc`) |
| Python | 3.15.0 |
| Vyn driver | stage 1 `vyn_selfhost.exe`, SHA-256 `BEFFF9E7F804A8768E704092752F127302D7C40D8D048FE26F151A090F2000CA`, built from the committed tree with `selfhost/build.ps1 -SelfLink` |
| Vyn runtime | `rt.obj` SHA-256 `39E1BF8D0983DD6BC925D6DEFE136A41F60234E5A7FF28A9DDAE66DA70F9391D` (11 411 B) |

## 2. Workloads

All arms implement the same four workloads and are driven by the same C++
harness pattern (`bench/common/harness.cpp`; `bench/vcpp/harness_vcpp.cpp` and
`bench/cpp_vtable/harness.cpp` for virtual dispatch). `n = 100 000 000`
(`native_n = call_n = 100000000`).

| Workload | What it measures |
|---|---|
| `native_host` | LCG loop (`x = x*1103515245 + 12345 & 2147483647`, sum `x & 255`) written in the host language |
| `native_cpp` | The same loop written in C++ |
| `host_to_cpp` | Host calls C++ `cpp_step(x)` (`x*3+1`) `n` times |
| `cpp_to_host` | C++ calls host `host_step(x)` (`x*3+1`) `n` times |

Each arm executable times each workload as best of 5 internal repetitions and
prints `workload <name> ms=<ms> checksum=<value>`. The driver runs **7
interleaved rounds** over the 6 arms (rotating the order each round, high
priority) and records the median, min and max of the 7 reported times per
workload. Startup wall time is the median of 9 interleaved launches with
`n = 0`.

## 3. Runtime (Win64, median ms over 7 interleaved rounds; min / max in brackets)

| Arm | native_host | native_cpp | host_to_cpp | cpp_to_host | host/native_cpp ratio | host_to_cpp/native_cpp | startup (median / min) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Vyn `extern "C"` | **93.503** [91.865, 96.237] | 94.354 [92.058, 100.334] | **50.100** [48.318, 63.773] | **49.902** [47.804, 57.754] | 0.9942 | 0.5248 | 21.250 / 17.673 |
| Vyn C++ ABI (vtable) | **97.488** [93.707, 101.413] | 92.462 [91.622, 97.096] | **104.444** [100.753, 107.081] | **102.833** [97.486, 105.186] | 1.0261 | 1.1213 | 20.607 / 17.564 |
| C++ pure vtable (baseline, not a §1.2 pair) | 94.346 [92.439, 103.793] | 93.496 [92.016, 110.621] | 101.778 [100.987, 125.211] | 101.137 [98.511, 105.086] | 1.0093 | 1.1061 | 22.406 / 17.742 |
| Rust FFI (`extern "C"`) | 94.230 [91.855, 95.776] | 93.619 [91.931, 97.320] | 47.926 [47.420, 49.425] | 48.220 [46.958, 52.947] | 0.9937 | 0.5142 | 19.736 / 18.099 |
| Rust `cxx` bridge | 94.814 [91.866, 98.443] | 94.698 [92.078, 96.062] | 50.393 [49.334, 53.099] | 50.655 [48.158, 51.906] | 1.0113 | 0.5386 | 21.024 / 17.415 |
| Zig `@cImport` | 117.614 [114.817, 119.950] | 94.123 [91.778, 98.780] | 48.772 [47.495, 51.411] | 48.980 [47.190, 49.850] | 1.2297 | 0.5095 | 19.038 / 17.722 |

- **Checksums** are identical across all arms and all 7 rounds:
  `native_host` / `native_cpp` = `12750000000`,
  `host_to_cpp` / `cpp_to_host` = `12326261514825405568`.
- **Cross-arm ratios** (median of per-round ratios):
  Vyn C++ vtable `cpp_to_host` / C++ pure vtable `cpp_to_host` = **0.9964**;
  Vyn C++ vtable `host_to_cpp` / C++ pure vtable `host_to_cpp` = **0.9975**;
  Rust FFI `host_to_cpp` / Vyn `extern "C"` `host_to_cpp` = 0.9656;
  Zig `host_to_cpp` / Vyn `extern "C"` `host_to_cpp` = 0.9672.
- The C++ pure vtable row is an **internal baseline** only, not one of the
  three pairs in [PLAN.md §1.2](../PLAN.md).

## 4. Build + link cost (Win64)

`clean` = compile every host/C++ source and link the executable in a clean
output directory, 5 repetitions per arm (prefix medians); `incremental` =
recompile only the host source and relink, 5 repetitions; `link only` = rerun
the link command, 5 repetitions. `rust_cxx` is a single `cargo build
--release --offline` (clean) and 3 incremental builds after touching
`src/main.rs`.

| Arm | clean build+link median (ms) | runs (ms) | incremental median (ms) | link-only median (ms) | exe bytes | exe SHA-256 (first 16) |
|---|---:|---|---:|---:|---:|---|
| Vyn `extern "C"` | **589.0** | 653.7, 586.2, 612.8, 589.0, 527.4 | 145.3 | 97.8 | 215 040 | `842DD2AB399AF965…` |
| Vyn C++ ABI (vtable) | **622.6** | 573.9, 696.2, 646.3, 579.7, 622.6 | 164.3 | 102.9 | 215 552 | `EBCCB66150760194…` |
| C++ pure vtable (baseline) | 582.7 | 679.9, 580.3, 581.2, 582.7, 609.9 | 165.2 | 103.5 | 145 408 | `6B48A5437A2055F7…` |
| Rust FFI (`extern "C"`) | 648.1 | 5 796.5 (cold first run), 688.6, 642.2, 637.2, 648.1 | 231.0 | 99.7 | 144 896 | `36CF270F8EA1F091…` |
| Rust `cxx` bridge | 14 128.4 (1 clean cargo build) | 14 128.4 | 1 329.2 | n/a (cargo links) | 137 216 | `AA505D0501F43DA1…` |
| Zig `@cImport` | 873.2 | 3 629.8 (cold first run), 697.3, 668.2, 930.0, 873.2 | 277.3 | 107.4 | 144 896 | `F70C50B19C07A458…` |

Vyn build breakdown (median of 5): host compile **37.2 ms**, `cpp_lib.cpp`
53.6 ms, C++ harness 393.6 ms, link 97.9 ms; Vyn C++ ABI vtable: host compile
51.5 ms, `cpp_lib.cpp` 53.6 ms, C++ harness 390.4 ms, link 106.1 ms. Most of
the wall time in every clang++ arm is compiling the C++ harness, not the host
object.

## 5. Hand-written glue (the three pairs in PLAN.md §1.2)

Glue lines = lines naming or crossing the foreign boundary by hand (foreign
declarations / bridge blocks / export attributes / interop shims); workload
bodies and the timing harness are not counted.

| Pair | Host source (lines) | Hand-written glue | C++ side | Thunk/mirror by hand |
|---|---|---|---|---|
| **Vyn – C++** (`extern "C"`) | `bench/vyn/host.vyn` 32 | 4 lines: 1 `extern "C"` declaration + 3 `export extern "C"` exports | shared `bench/common/cpp_lib.h` + `cpp_lib.cpp` | none |
| **Vyn – C++** (C++ ABI vtable) | `bench/vcpp/host.vyn` 55 | `StepIface` interface 3 lines + 2 `extern "C"` shims (`host_make`/`host_drop`, 10 lines) | `harness_vcpp.cpp` 73 lines (incl. 5-line `Host` vtable mirror) | no mangled thunk; 5-line class mirror for the vtable call |
| **Rust – C++** (FFI) | `bench/rust_ffi/host.rs` 33 | 3 `#[no_mangle] extern "C"` exports + 1 `extern "C"` block | shared harness + `cpp_lib.h` | none |
| **Rust – C++** (`cxx`) | `bench/rust_cxx/src/main.rs` 53 | `#[cxx::bridge]` block 13 lines + `build.rs` 14 lines | generated bridge | generated by `cxx-build` |
| **Zig – C++** | `bench/zig/host.zig` 29 | `@cImport` 3 lines + 3 `export fn ... callconv(.C)` | `bench/zig/cpp_lib.h` 14 lines (same header as common) | none |
| C++ pure vtable (baseline) | `bench/cpp_vtable/host_impl.cpp` 34 | — | own `harness.cpp` 51 lines | — |

## 6. Summary for PLAN.md §1.2

| Pair | Link mechanism | Build/link cost (Win64) | Runtime (Win64) | Size / hand glue | Status |
|---|---|---|---|---|---|
| **Vyn – C++** | direct object + C++ ABI, two-way (`extern "C++"` / vtable / RTTI) | `extern "C"` 589.0 ms clean, 145.3 ms incremental; C++ ABI 622.6 ms clean, 164.3 ms incremental | `native_host` 93.5 ms (0.99× C++ `native_cpp`); `host_to_cpp` 50.1 ms (Rust FFI 47.9, Zig 48.8); C++ ABI vtable `cpp_to_host` 102.8 ms (0.996× C++ vtable) | exe 215 040 / 215 552 B; 4 glue lines (`extern "C"`) or 3-line interface + 2 shims (vtable) | ✅ đo Win64; Linux chưa đo |
| **Rust – C++** | `extern "C"` FFI / `cxx` bridge | FFI 648.1 ms clean, 231.0 ms incremental; `cxx` 14 128.4 ms clean, 1 329.2 ms incremental | FFI `native_host` 94.2 ms; `host_to_cpp` 47.9 ms; `cxx` `host_to_cpp` 50.4 ms | exe 144 896 / 137 216 B; 3 exports + 1 extern block (FFI) or 13-line bridge + build.rs (cxx) | ✅ đo Win64; Linux chưa đo |
| **Zig – C++** | `@cImport` / `extern` + link C++ | 873.2 ms clean, 277.3 ms incremental | `native_host` 117.6 ms; `host_to_cpp` 48.8 ms | exe 144 896 B; `@cImport` 3 lines + 3 `callconv(.C)` exports | ✅ đo Win64; Linux chưa đo |

Linux x64 (Itanium ABI) columns stay **chưa đo** in this release.

## 7. Previous milestones (context, measured separately)

- **P1 in 0.7.2** (same harness family, measured during P1; see
  `selfhost/I_NOTES.md` §P1): `native_host` 174.80 → 95.61 ms (1.83×);
  `extern "C"` `host_to_cpp` 150.54 → 49.47 ms (3.04×); C++ ABI
  `cpp_to_host` 111.32 → 102.80 ms (1.076 → 0.976× C++ vtable).
- **Preliminary 0.7.1 baseline** (out-of-tree, 2026-12-27, PLAN.md §6):
  Vyn `extern "C"` `native_host` 213.35 ms, `host_to_cpp` 186.78 ms;
  Rust FFI `host_to_cpp` 58.41 ms; Zig 58.24 ms. Those numbers were taken
  before P1/I11 and are **not** the official X1 table above.

## 8. Reproduce

From the repository root, with the Win64 toolchains on `PATH` (clang++,
rustc/cargo with `cxx` 1.0.206 in the local cargo cache, zig, MSVC CRT/SDK):

```powershell
# 1. build stage 1 from the committed tree (prints the stage1 path; -Stage1File saves it)
pwsh -NoProfile -File selfhost/build.ps1 -TempRoot <temp>/vyn -SelfLink -Stage1File <temp>/stage1.txt

# 2. run the six arms, 7 interleaved rounds, n = 100M
python bench/run_bench.py --driver <stage1>/vyn_selfhost.exe \
    --runtime <run-dir>/rt.obj --rounds 7 --n 100000000 \
    --work <temp>/bench_work --out <temp>/bench.json
```

The driver keeps every compiled artifact under `--work` (default: a fresh temp
directory); nothing is written into the repository. The JSON contains the
per-round runs, medians/min/max, checksums, build step times and exe SHA-256
for every arm.
