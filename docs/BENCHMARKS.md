# Benchmarks — Vyn 0.7.3 (Z1)

> **Status (0.7.3 / Z1).** Measured on **GitHub-hosted runners** in one workflow
> run: [`benchmark` run 52285308117](https://github.com/vynlang/vyn/actions/runs/52285308117)
> at commit `76c2baf` (`76c2baf0b0e0`), for **Linux x64 (Itanium ABI)** on
> `ubuntu-latest` and **Win64 (MSVC ABI)** on `windows-latest`. The driver
> reports `vyn 0.7.2 (76c2baf0b0e0)` because the run was taken before the
> 0.7.3 version-string bump (`Z1d`); the compiler source is the one shipped as
> 0.7.3 apart from the version string and the refreshed Linux seed. Every number
> below comes from the two JSON artifacts of that run; nothing is estimated and
> no cell is filled from memory. The JSON artifacts are not committed to the
> repository.

## 1. Environment

| Item | Linux x64 (`bench-linux`) | Win64 (`bench-win64`) |
|---|---|---|
| Date | 2026-12-28 | 2026-12-28 |
| Workflow run | `52285308117` (job `bench-linux`) | `52285308117` (job `bench-win64`) |
| Commit | `76c2baf0b0e0` | `76c2baf0b0e0` |
| Vyn driver version | `vyn 0.7.2 (76c2baf0b0e0)` (0.7.3 edge tree) | `vyn 0.7.2 (76c2baf0b0e0)` (0.7.3 edge tree) |
| Runner image | `ubuntu26 20261214.36.1` (ubuntu-latest) | `win25-vs2026 20261213.340.1` (windows-latest) |
| OS | Ubuntu 26.04, kernel `7.0.0-1024-azure` (`#25-Ubuntu SMP PREEMPT Wed Dec 2 14:21:04 UTC 2026 x86_64`) | Windows Server 2025 Datacenter 10.0.26100 (build 26100), x64 |
| CPU | AMD EPYC 7763 64-Core Processor, 4 vCPU (2 cores/socket × 2 threads) | AMD EPYC 9V74, 2 cores / 4 logical processors |
| C++ compiler | Ubuntu clang 21.1.8 (`6ubuntu1`), `/usr/lib/llvm-21/bin/clang++`; `-O2 -std=c++17` | clang 21.1.6 (LLVM 21.1.6 Windows archive); `-target x86_64-pc-windows-msvc -D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH -O2 -std=c++17` |
| Linker | GNU ld (GNU Binutils for Ubuntu) 2.46 | MSVC `link.exe` from the `win25-vs2026` image (invoked by clang++) |
| Other C++ compiler | g++ 15.2.0 present, not used by the benchmark | — |
| Rust | rustc 1.100.1 (20ddd0171 2026-11-25), cargo 1.100.1; `cxx`/`cxx-build` 1.0.206 | rustc 1.100.1 (20ddd0171 2026-11-25), cargo 1.100.1; `cxx`/`cxx-build` 1.0.206 |
| Zig | 0.13.0 (`-O ReleaseFast -target x86_64-linux-gnu`) | 0.13.0 (`-O ReleaseFast -target x86_64-windows-msvc`) |
| Python | 3.14.4 | 3.12.10 |
| Cargo mode | network (`--cargo-network`) | network (`--cargo-network`) |
| Vyn driver | stage 1 `vyn_selfhost`, SHA-256 `C1382F1E825D2964D0AB7553E174A7521CF015A0B44BA1F82C6C585194518D86`, built by `selfhost/build.sh` | stage 1 `vyn_selfhost.exe`, SHA-256 `9B5BD6E699EBC57D76A52EF5D7107776D8D92B9D6C21A3A1FD50CA150FB97A6A`, built by `selfhost/build.ps1` |
| Vyn runtime | `rt.o` SHA-256 `1674BA5BD9F67718BE61D5A2DA4145D268B73ADC98FA183D935989B795FC4EF2` | `rt.obj` SHA-256 `39E1BF8D0983DD6BC925D6DEFE136A41F60234E5A7FF28A9DDAE66DA70F9391D` |

Both runners are shared GitHub-hosted VMs (2–4 vCPU), not the local
i3-1215U machine used for the 0.7.2 `X1` table. **Compare numbers only within
this CI run** (Linux vs Win64 in the tables below); the 0.7.2 local table is
kept in §7 for reference only and is not directly comparable.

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

## 3. Runtime (median ms over 7 interleaved rounds; min / max in brackets)

### 3.1 Linux x64 (Itanium ABI, Ubuntu clang 21.1.8, runner `ubuntu26`)

| Arm | native_host | native_cpp | host_to_cpp | cpp_to_host | host/native_cpp ratio | host_to_cpp/native_cpp | startup (median / min) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Vyn `extern "C"` | **127.572** [127.496, 127.689] | 128.168 [128.150, 128.195] | **155.413** [155.337, 155.458] | **155.456** [155.405, 155.484] | 0.9955 | 1.2126 | 1.264 / 1.238 |
| Vyn C++ ABI (vtable) | **127.748** [127.594, 127.893] | 132.062 [132.009, 132.082] | **155.457** [155.364, 155.521] | **155.386** [155.355, 155.478] | 0.9677 | 1.1772 | 1.293 / 1.250 |
| C++ pure vtable (baseline, not a §1.2 pair) | 132.060 [132.050, 132.084] | 128.159 [128.138, 128.213] | 155.439 [155.412, 155.510] | 155.389 [155.352, 155.412] | 1.0304 | 1.2127 | 1.280 / 1.257 |
| Rust FFI (`extern "C"`) | 132.048 [132.016, 132.107] | 128.147 [128.133, 128.215] | 155.396 [155.322, 155.468] | 155.387 [155.285, 155.557] | 1.0304 | 1.2126 | 1.293 / 1.259 |
| Rust `cxx` bridge | 128.162 [128.143, 128.201] | 128.156 [128.101, 128.187] | 279.703 [279.587, 279.824] | 186.556 [186.386, 186.616] | 1.0002 | 2.1827 | 1.443 / 1.410 |
| Zig `@cImport` | 155.365 [155.343, 155.477] | 128.164 [128.136, 128.193] | 155.394 [155.344, 155.518] | 155.377 [155.292, 155.442] | 1.2123 | 1.2125 | 1.275 / 1.254 |

### 3.2 Win64 (MSVC ABI, clang 21.1.6, runner `win25-vs2026`)

| Arm | native_host | native_cpp | host_to_cpp | cpp_to_host | host/native_cpp ratio | host_to_cpp/native_cpp | startup (median / min) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Vyn `extern "C"` | **144.520** [144.339, 144.820] | 144.995 [144.817, 145.145] | **176.240** [176.179, 176.303] | **176.279** [176.155, 176.346] | 0.9963 | 1.2151 | 5.336 / 5.129 |
| Vyn C++ ABI (vtable) | **144.722** [144.324, 145.067] | 145.208 [145.135, 145.292] | **176.422** [176.364, 176.482] | **176.383** [176.339, 176.539] | 0.9961 | 1.2150 | 5.371 / 5.172 |
| C++ pure vtable (baseline, not a §1.2 pair) | 145.143 [144.368, 145.225] | 145.118 [144.972, 145.137] | 176.421 [176.240, 176.491] | 176.377 [176.312, 176.467] | 1.0001 | 1.2160 | 5.277 / 5.124 |
| Rust FFI (`extern "C"`) | 145.150 [144.871, 145.198] | 145.151 [145.131, 145.243] | 176.235 [176.213, 176.501] | 176.279 [176.195, 177.156] | 0.9998 | 1.2141 | 5.333 / 5.243 |
| Rust `cxx` bridge | 145.156 [144.645, 145.380] | 145.106 [144.291, 145.203] | 211.631 [211.581, 211.762] | 211.591 [211.529, 211.625] | 1.0012 | 1.4585 | 5.985 / 5.749 |
| Zig `@cImport` | 176.053 [175.989, 176.190] | 145.094 [144.816, 145.197] | 177.209 [176.693, 184.026] | 176.252 [176.162, 176.365] | 1.2137 | 1.2226 | 5.378 / 5.158 |

- **Checksums** are identical across all arms and all 7 rounds on both
  platforms: `native_host` / `native_cpp` = `12750000000`,
  `host_to_cpp` / `cpp_to_host` = `12326261514825405568`.
- **Cross-arm ratios** (median of per-round ratios):
  - Linux x64: Vyn C++ vtable `cpp_to_host` / C++ pure vtable `cpp_to_host` =
    **1.0000**; Vyn C++ vtable `host_to_cpp` / C++ pure vtable `host_to_cpp` =
    **1.0001**; Rust FFI `host_to_cpp` / Vyn `extern "C"` `host_to_cpp` =
    **1.0000**; Zig `host_to_cpp` / Vyn `extern "C"` `host_to_cpp` = **0.9998**.
  - Win64: Vyn C++ vtable `cpp_to_host` / C++ pure vtable `cpp_to_host` =
    **1.0003**; Vyn C++ vtable `host_to_cpp` / C++ pure vtable `host_to_cpp` =
    **0.9998**; Rust FFI `host_to_cpp` / Vyn `extern "C"` `host_to_cpp` =
    **1.0000**; Zig `host_to_cpp` / Vyn `extern "C"` `host_to_cpp` = **1.0057**.
- The C++ pure vtable row is an **internal baseline** only, not one of the
  three pairs in [PLAN.md §1.2](https://github.com/vynlang/vyn/blob/main/PLAN.md).
- Two rows are reported exactly as measured: `rust_cxx` cross-boundary times
  are higher than the other arms on both platforms (Linux 279.703 / 186.556 ms,
  Win64 211.631 / 211.591 ms), and Zig `native_host` is higher than
  `native_cpp` on both platforms (Linux 155.365 vs 128.164 ms, Win64 176.053 vs
  145.094 ms). No number was adjusted; all 7 per-round values and the matching
  checksums are in the uploaded JSON artifacts.

## 4. Build + link cost

`clean` = compile every host/C++ source and link the executable in a clean
output directory, 5 repetitions per arm (medians); `incremental` =
recompile only the host source and relink, 5 repetitions; `link only` = rerun
the link command, 5 repetitions. `rust_cxx` is a single `cargo build
--release` (clean, network mode on CI) and 3 incremental builds after touching
`src/main.rs`.

### 4.1 Linux x64

| Arm | clean build+link median (ms) | runs (ms) | incremental median (ms) | link-only median (ms) | exe bytes | exe SHA-256 (first 16) |
|---|---:|---|---:|---:|---:|---|
| Vyn `extern "C"` | **245.8** | 2032.6 (cold first run), 245.6, 249.0, 245.5, 245.8 | 79.4 | 58.8 | 24 360 | `F067754D7265C703…` |
| Vyn C++ ABI (vtable) | **265.2** | 277.5, 378.6, 261.8, 265.2, 261.8 | 83.2 | 59.6 | 24 960 | `E8F231F7B5B396D3…` |
| C++ pure vtable (baseline) | 263.6 | 270.9, 267.9, 262.1, 263.3, 263.6 | 97.1 | 60.0 | 17 176 | `B838528AB8191889…` |
| Rust FFI (`extern "C"`) | 287.6 | 8069.8 (cold first run), 280.7, 281.1, 287.6, 304.0 | 127.4 | 62.2 | 16 592 | `0F81EEF84AAE24DA…` |
| Rust `cxx` bridge | 9 748.0 (1 clean cargo build) | 9 748.0 | 541.6 | n/a (cargo links) | 453 712 | `DB5B08FC0F2DE868…` |
| Zig `@cImport` | 285.6 | 541.6, 284.6, 285.8, 283.9, 285.6 | 118.7 | 59.5 | 21 024 | `9B4DE3845C527CA2…` |

Vyn build breakdown (median of 5): host compile **21.3 ms**, `cpp_lib.cpp`
31.3 ms, C++ harness 135.5 ms, link 58.4 ms; Vyn C++ ABI vtable: host compile
24.3 ms, `cpp_lib.cpp` 31.8 ms, C++ harness 142.3 ms, link 62.1 ms.

### 4.2 Win64 (CI)

| Arm | clean build+link median (ms) | runs (ms) | incremental median (ms) | link-only median (ms) | exe bytes | exe SHA-256 (first 16) |
|---|---:|---|---:|---:|---:|---|
| Vyn `extern "C"` | **742.4** | 1328.1, 724.5, 742.4, 734.8, 769.0 | 141.9 | 101.9 | 215 040 | `66D451993EB5A08D…` |
| Vyn C++ ABI (vtable) | **717.3** | 720.2, 712.5, 715.3, 717.3, 719.8 | 129.4 | 97.4 | 215 552 | `47AB8A35C1D57127…` |
| C++ pure vtable (baseline) | 743.5 | 743.5, 740.6, 723.6, 1069.2, 813.0 | 179.7 | 112.2 | 146 432 | `7DCD89EB46FAA2D0…` |
| Rust FFI (`extern "C"`) | 852.2 | 11927.6 (cold first run), 1150.6, 852.2, 836.1, 792.3 | 211.5 | 93.1 | 144 896 | `F8EBE92058838F48…` |
| Rust `cxx` bridge | 17 190.3 (1 clean cargo build) | 17 190.3 | 1 176.3 | n/a (cargo links) | 144 896 | `3121734DB638F1DC…` |
| Zig `@cImport` | 821.5 | 1442.4, 821.5, 818.6, 822.8, 810.1 | 235.5 | 91.9 | 144 896 | `C6C48D8FE60E2FE7…` |

Vyn build breakdown (median of 5): host compile **30.2 ms**, `cpp_lib.cpp`
54.0 ms, C++ harness 560.2 ms, link 101.0 ms; Vyn C++ ABI vtable: host compile
33.2 ms, `cpp_lib.cpp` 52.9 ms, C++ harness 534.5 ms, link 97.2 ms. Most of
the wall time in every clang++ arm is compiling the C++ harness, not the host
object. The Linux `rust_cxx` executable (453 712 B) is recorded as built by
`cargo` on that runner; it is larger than the Win64 one (144 896 B).

## 5. Hand-written glue (the three pairs in PLAN.md §1.2)

Glue lines = lines naming or crossing the foreign boundary by hand (foreign
declarations / bridge blocks / export attributes / interop shims); workload
bodies and the timing harness are not counted. The sources are the same on
both platforms.

| Pair | Host source (lines) | Hand-written glue | C++ side | Thunk/mirror by hand |
|---|---|---|---|---|
| **Vyn – C++** (`extern "C"`) | `bench/vyn/host.vyn` 32 | 4 lines: 1 `extern "C"` declaration + 3 `export extern "C"` exports | shared `bench/common/cpp_lib.h` + `cpp_lib.cpp` | none |
| **Vyn – C++** (C++ ABI vtable) | `bench/vcpp/host.vyn` 55 | `StepIface` interface 3 lines + 2 `extern "C"` shims (`host_make`/`host_drop`, 10 lines) | `harness_vcpp.cpp` 73 lines (incl. 5-line `Host` vtable mirror) | no mangled thunk; 5-line class mirror for the vtable call |
| **Rust – C++** (FFI) | `bench/rust_ffi/host.rs` 33 | 3 `#[no_mangle] extern "C"` exports + 1 `extern "C"` block | shared harness + `cpp_lib.h` | none |
| **Rust – C++** (`cxx`) | `bench/rust_cxx/src/main.rs` 53 | `#[cxx::bridge]` block 13 lines + `build.rs` 14 lines | generated bridge | generated by `cxx-build` |
| **Zig – C++** | `bench/zig/host.zig` 29 | `@cImport` 3 lines + 3 `export fn ... callconv(.C)` | `bench/zig/cpp_lib.h` 14 lines (same header as common) | none |
| C++ pure vtable (baseline) | `bench/cpp_vtable/host_impl.cpp` 34 | — | own `harness.cpp` 51 lines | — |

## 6. Summary for PLAN.md §1.2

| Pair | Link mechanism | Build/link cost (Linux x64 / Win64-CI) | Runtime (Linux x64 / Win64-CI) | Size / hand glue | Status |
|---|---|---|---|---|---|
| **Vyn – C++** | direct object + C++ ABI, two-way (`extern "C++"` / vtable / RTTI) | Linux: `extern "C"` 245.8 ms clean, 79.4 ms incremental; C++ ABI 265.2 ms clean, 83.2 ms incremental. Win64-CI: `extern "C"` 742.4 ms clean, 141.9 ms incremental; C++ ABI 717.3 ms clean, 129.4 ms incremental | Linux: `native_host` 127.6 ms (0.996× C++ `native_cpp`); `host_to_cpp` 155.4 ms (Rust FFI 155.4, Zig 155.4); C++ ABI `cpp_to_host` 155.4 ms (1.000× C++ vtable). Win64-CI: `native_host` 144.5 ms (0.996×); `host_to_cpp` 176.2 ms (Rust FFI 176.2, Zig 177.2); C++ ABI `cpp_to_host` 176.4 ms (1.000× C++ vtable) | Linux exe 24 360 / 24 960 B; Win64 exe 215 040 / 215 552 B; 4 glue lines (`extern "C"`) or 3-line interface + 2 shims (vtable) | ✅ đo Linux + Win64-CI |
| **Rust – C++** | `extern "C"` FFI / `cxx` bridge | Linux: FFI 287.6 ms clean, 127.4 ms incremental; `cxx` 9 748.0 ms clean, 541.6 ms incremental. Win64-CI: FFI 852.2 ms clean, 211.5 ms incremental; `cxx` 17 190.3 ms clean, 1 176.3 ms incremental | Linux: FFI `native_host` 132.0 ms, `host_to_cpp` 155.4 ms; `cxx` `host_to_cpp` 279.7 ms. Win64-CI: FFI `native_host` 145.2 ms, `host_to_cpp` 176.2 ms; `cxx` `host_to_cpp` 211.6 ms | Linux exe 16 592 / 453 712 B; Win64 exe 144 896 / 144 896 B; 3 exports + 1 extern block (FFI) or 13-line bridge + build.rs (cxx) | ✅ đo Linux + Win64-CI |
| **Zig – C++** | `@cImport` / `extern` + link C++ | Linux: 285.6 ms clean, 118.7 ms incremental. Win64-CI: 821.5 ms clean, 235.5 ms incremental | Linux: `native_host` 155.4 ms; `host_to_cpp` 155.4 ms. Win64-CI: `native_host` 176.1 ms; `host_to_cpp` 177.2 ms | Linux exe 21 024 B; Win64 exe 144 896 B; `@cImport` 3 lines + 3 `callconv(.C)` exports + header 14 lines | ✅ đo Linux + Win64-CI |

All three pairs in §1.2 now have measured numbers on both **Linux x64
(Itanium ABI)** and **Win64 (MSVC ABI)** from the same workflow run; no cell
is `chưa đo`.

## 7. Previous milestones (context, measured separately)

### 7.1 Win64 local 0.7.2 (`X1`, i3-1215U) — superseded, kept for reference

Measured on the committed 0.7.2 tree (I11 commit `be244a5`,
`vyn 0.7.1 (be244a5e22aa)`) on a local Windows 11 Home Single Language
10.0.26300 machine: Intel Core i3-1215U (6 cores / 8 logical), clang++ 21.1.6,
MSVC `link.exe` 14.51.36248.0, rustc/cargo 1.97.1, `cxx` 1.0.206, Zig 0.13.0,
Python 3.15.0; stage 1 `vyn_selfhost.exe` `BEFFF9E7F804A8768E704092752F127302D7C40D8D048FE26F151A090F2000CA`,
`rt.obj` `39E1BF8D0983DD6BC925D6DEFE136A41F60234E5A7FF28A9DDAE66DA70F9391D`.
Linux x64 was `chưa đo` in 0.7.2. This machine differs from the CI runners
above, so these numbers are context only.

| Arm | native_host | native_cpp | host_to_cpp | cpp_to_host | host/native_cpp ratio | host_to_cpp/native_cpp | startup (median / min) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Vyn `extern "C"` | **93.503** [91.865, 96.237] | 94.354 [92.058, 100.334] | **50.100** [48.318, 63.773] | **49.902** [47.804, 57.754] | 0.9942 | 0.5248 | 21.250 / 17.673 |
| Vyn C++ ABI (vtable) | **97.488** [93.707, 101.413] | 92.462 [91.622, 97.096] | **104.444** [100.753, 107.081] | **102.833** [97.486, 105.186] | 1.0261 | 1.1213 | 20.607 / 17.564 |
| C++ pure vtable (baseline, not a §1.2 pair) | 94.346 [92.439, 103.793] | 93.496 [92.016, 110.621] | 101.778 [100.987, 125.211] | 101.137 [98.511, 105.086] | 1.0093 | 1.1061 | 22.406 / 17.742 |
| Rust FFI (`extern "C"`) | 94.230 [91.855, 95.776] | 93.619 [91.931, 97.320] | 47.926 [47.420, 49.425] | 48.220 [46.958, 52.947] | 0.9937 | 0.5142 | 19.736 / 18.099 |
| Rust `cxx` bridge | 94.814 [91.866, 98.443] | 94.698 [92.078, 96.062] | 50.393 [49.334, 53.099] | 50.655 [48.158, 51.906] | 1.0113 | 0.5386 | 21.024 / 17.415 |
| Zig `@cImport` | 117.614 [114.817, 119.950] | 94.123 [91.778, 98.780] | 48.772 [47.495, 51.411] | 48.980 [47.190, 49.850] | 1.2297 | 0.5095 | 19.038 / 17.722 |

Build + link cost on that machine (median of 5, `rust_cxx` one clean / 3
incremental): Vyn `extern "C"` 589.0 ms clean, 145.3 ms incremental, 97.8 ms
link-only, 215 040 B; Vyn C++ ABI vtable 622.6 ms clean, 164.3 ms incremental,
102.9 ms link-only, 215 552 B; C++ pure vtable 582.7 ms, 165.2 ms, 103.5 ms,
145 408 B; Rust FFI 648.1 ms clean, 231.0 ms incremental, 99.7 ms link-only,
144 896 B; Rust `cxx` 14 128.4 ms clean, 1 329.2 ms incremental, 137 216 B;
Zig 873.2 ms clean, 277.3 ms incremental, 107.4 ms link-only, 144 896 B.
Cross-arm ratios: Vyn C++ vtable `cpp_to_host` / C++ pure vtable = 0.9964,
`host_to_cpp` / C++ pure vtable = 0.9975; Rust FFI `host_to_cpp` / Vyn
`extern "C"` = 0.9656; Zig `host_to_cpp` / Vyn `extern "C"` = 0.9672.

### 7.2 Other earlier context

- **P1 in 0.7.2** (same harness family, measured during P1; see
  `selfhost/I_NOTES.md` §P1): `native_host` 174.80 → 95.61 ms (1.83×);
  `extern "C"` `host_to_cpp` 150.54 → 49.47 ms (3.04×); C++ ABI
  `cpp_to_host` 111.32 → 102.80 ms (1.076 → 0.976× C++ vtable).
- **Preliminary 0.7.1 baseline** (out-of-tree, 2026-12-27, PLAN.md §6):
  Vyn `extern "C"` `native_host` 213.35 ms, `host_to_cpp` 186.78 ms;
  Rust FFI `host_to_cpp` 58.41 ms; Zig 58.24 ms. Those numbers were taken
  before P1/I11 and are **not** the official table above.

## 8. Reproduce

The official numbers come from the `benchmark` GitHub Actions workflow
([`.github/workflows/bench.yml`](https://github.com/vynlang/vyn/blob/main/.github/workflows/bench.yml)), which has
two jobs: `bench-linux` on `ubuntu-latest` and `bench-win64` on
`windows-latest`. Each job bootstraps stage 1 and the runtime from the
checked-in seeds and runs the same command:

```bash
# Linux (bench-linux job; Ubuntu 26.04 LLVM 21 packages: clang 21.1.8 + llvm-21-dev)
bash selfhost/build.sh --llvm-root /usr/lib/llvm-21 \
    --temp-root <temp>/z1_bootstrap --stage1-file <temp>/stage1.txt

python3 bench/run_bench.py --driver <stage1>/vyn_selfhost \
    --runtime <run-dir>/rt.o --clang /usr/lib/llvm-21/bin/clang++ \
    --platform linux --cargo-network \
    --rounds 7 --n 100000000 --work <temp>/z1_work_linux --out <temp>/bench-linux-x64.json
```

```powershell
# Windows (bench-win64 job; LLVM 21.1.6 archive)
pwsh -NoProfile -File selfhost\build.ps1 -LlvmRoot C:\LLVM\clang+llvm-21.1.6-x86_64-pc-windows-msvc \
    -TempRoot <temp>/z1_bootstrap -Stage1File <temp>/stage1.txt

python bench/run_bench.py --driver <stage1>\vyn_selfhost.exe \
    --runtime <run-dir>\rt.obj --platform win64 --cargo-network \
    --rounds 7 --n 100000000 --work <temp>/z1_work_win64 --out <temp>/bench-win64.json
```

On GitHub, trigger the workflow via `workflow_dispatch` (or by pushing a
change under `bench/**` or the workflow file) and download the artifacts
(`bench-linux-x64`, `bench-win64`, each with the JSON, text table, runner
info and Linux bootstrap log):

```bash
gh workflow run bench.yml -R vynlang/vyn
gh run list -R vynlang/vyn --workflow bench.yml -L 3
gh run download <run-id> -R vynlang/vyn -D <temp>/bench-artifacts
```

The driver keeps every compiled artifact under `--work` (default: a fresh temp
directory); nothing is written into the repository. The JSON contains the
per-round runs, medians/min/max, checksums, build step times, exe SHA-256 and
the driver/runtime SHA-256 for every arm; the artifact files for the run above
are kept outside the repository and are not committed.
