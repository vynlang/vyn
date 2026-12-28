#!/usr/bin/env python3
"""X1 benchmark driver for Vyn 0.7.2 (Win64 / MSVC ABI and Linux x64 / Itanium ABI).

Builds the six benchmark arms from the checked-in sources under bench/ into a
private work directory, measures clean/incremental build+link cost, then runs
the arms interleaved for >= 5 rounds and records wall-clock medians, min/max,
per-workload checksums and binary sizes in JSON.

Arms:
  vyn         Vyn  extern "C"   (C ABI free-function calls)
  vcpp        Vyn  C++ ABI      (Itanium/MSVC vtable dispatch + virtual calls)
  cpp_vtable  C++  pure vtable  (internal baseline; not a pair in PLAN.md 1.2)
  rust_ffi    Rust extern "C"   (rustc staticlib + C++ harness)
  rust_cxx    Rust cxx bridge   (cargo + cxx-build)
  zig         Zig  @cImport     (extern C + link C++)

Everything the build produces stays in --work (default: a fresh temp dir),
never in the repository.  Run from the repository root, for example:

  python bench/run_bench.py --driver <stage1>/vyn_selfhost.exe \
      --runtime <run>/rt.obj --rounds 7 --n 100000000 --out results.json

  # Linux x64 (stage 1 from selfhost/build.sh, rt.o from the same run)
  python3 bench/run_bench.py --driver <run>/stage1/vyn_selfhost \
      --runtime <run>/rt.o --rounds 7 --n 100000000 --out results.json

The platform is chosen from the host (--platform win64|linux overrides it).
Win64 uses clang++ -target x86_64-pc-windows-msvc, MSVC link.exe, .obj/.exe
and rt.obj; Linux uses native clang++, .o (no .exe suffix), rt.o and links
Vyn objects with -no-pie.  The Vyn arm passes --target msvc or itanium.

Requires: clang++ (x86_64-pc-windows-msvc on Win64; native on Linux), rustc,
cargo (cxx 1.0.206; Win64 local builds --offline from the registry cache,
Linux/CI fetch the pinned crates unless --cargo-offline), zig 0.13, and on
Win64 the MSVC CRT/SDK on PATH.
"""

import argparse
import hashlib
import json
import os
import pathlib
import re
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

BENCH = pathlib.Path(__file__).resolve().parent
ARMS = ["vyn", "vcpp", "cpp_vtable", "rust_ffi", "rust_cxx", "zig"]
WORKLOADS = ["native_host", "native_cpp", "host_to_cpp", "cpp_to_host"]


def sha256(path):
    return hashlib.sha256(pathlib.Path(path).read_bytes()).hexdigest().upper()


def run(cmd, cwd=None, env=None, high_priority=False):
    e = os.environ.copy()
    if env:
        e.update(env)
    kw = {}
    if high_priority and hasattr(subprocess, "HIGH_PRIORITY_CLASS"):
        kw["creationflags"] = subprocess.HIGH_PRIORITY_CLASS
    t0 = time.perf_counter()
    p = subprocess.run([str(c) for c in cmd], cwd=str(cwd) if cwd else None, env=e,
                       capture_output=True, text=True, **kw)
    dt = time.perf_counter() - t0
    if p.returncode != 0:
        raise RuntimeError("command failed (%s): %s\nSTDOUT:\n%s\nSTDERR:\n%s"
                           % (p.returncode, cmd, p.stdout[-3000:], p.stderr[-3000:]))
    return dt, p.stdout


def clean(d, pats):
    for p in pathlib.Path(d).glob("*"):
        if any(p.match(x) for x in pats) and p.is_file():
            p.unlink()


def parse_workloads(out):
    res = {}
    for line in out.splitlines():
        m = re.match(r"workload (\w+) ms=([0-9.]+) checksum=(\d+)", line.strip())
        if m:
            res[m.group(1)] = (float(m.group(2)), int(m.group(3)))
    if sorted(res) != sorted(WORKLOADS):
        raise RuntimeError("unexpected workload output:\n" + out)
    return res


def copy_src(src, dst):
    pathlib.Path(dst).parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, dst)


class Builder:
    def __init__(self, args):
        self.a = args
        self.work = pathlib.Path(args.work)
        self.platform = args.platform
        self.is_linux = self.platform == "linux"
        self.ext = "" if self.is_linux else ".exe"
        self.obj = ".o" if self.is_linux else ".obj"
        self.staticlib = "libhost.a" if self.is_linux else "host.lib"
        self.vyn_target = "itanium" if self.is_linux else "msvc"
        if self.is_linux:
            self.cxx = [args.clang, "-O2", "-std=c++17"]
            self.cc = [args.clang, "-O2"]
        else:
            # GitHub's windows-latest ships an MSVC STL that rejects Clang < 22
            # with STL1000; the STL's own escape hatch lets Clang 21 compile
            # the harness (<chrono>/<cstdio> only).
            self.cxx = [args.clang, "-target", "x86_64-pc-windows-msvc",
                        "-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH", "-O2", "-std=c++17"]
            self.cc = [args.clang, "-target", "x86_64-pc-windows-msvc", "-O2"]
        self.cargo_build = ["build", "--release"]
        if args.cargo_mode == "offline":
            self.cargo_build.append("--offline")

    def prepare(self):
        for arm in ARMS:
            (self.work / arm).mkdir(parents=True, exist_ok=True)
        # Vyn sources are copied so the generated .vym never lands in the repo.
        copy_src(BENCH / "vyn" / "host.vyn", self.work / "vyn" / "host.vyn")
        copy_src(BENCH / "vcpp" / "host.vyn", self.work / "vcpp" / "host.vyn")
        copy_src(BENCH / "vcpp" / "harness_vcpp.cpp", self.work / "vcpp" / "harness_vcpp.cpp")
        copy_src(BENCH / "cpp_vtable" / "host_impl.cpp", self.work / "cpp_vtable" / "host_impl.cpp")
        copy_src(BENCH / "cpp_vtable" / "harness.cpp", self.work / "cpp_vtable" / "harness.cpp")
        copy_src(BENCH / "rust_ffi" / "host.rs", self.work / "rust_ffi" / "host.rs")
        copy_src(BENCH / "zig" / "host.zig", self.work / "zig" / "host.zig")
        copy_src(BENCH / "zig" / "cpp_lib.h", self.work / "zig" / "cpp_lib.h")
        for name in ["Cargo.toml", "Cargo.lock", "build.rs"]:
            copy_src(BENCH / "rust_cxx" / name, self.work / "rust_cxx" / name)
        for name in ["cpp_lib.h", "cpp_lib.cpp", "harness.cpp", "main.rs"]:
            copy_src(BENCH / "rust_cxx" / "src" / name, self.work / "rust_cxx" / "src" / name)

    def cmd_host_vyn(self, arm):
        d = self.work / arm
        src = "host.vyn"
        return [self.a.driver, src, "-c", "-o", "host" + self.obj,
                "--target", self.vyn_target], d

    def steps(self, arm):
        """Return ordered (name, cmd, cwd) build steps for one arm."""
        w = self.work
        common = BENCH / "common"
        cxx = self.cxx
        obj = self.obj
        ext = self.ext
        libs = ["-lpthread", "-ldl", "-lm"] if self.is_linux else []
        if arm in ("vyn", "vcpp"):
            d = w / arm
            host, _ = self.cmd_host_vyn(arm)
            harness = "harness_vcpp.cpp" if arm == "vcpp" else str(common / "harness.cpp")
            exe = "bench_%s%s" % (arm, ext)
            link = cxx + ["harness" + obj, "cpp_lib" + obj, "host" + obj, self.a.runtime]
            if self.is_linux:
                link.append("-no-pie")
            link += ["-o", exe]
            return [
                ("host_compile", host, d),
                ("cpp_lib", cxx + ["-I", str(common), "-c", str(common / "cpp_lib.cpp"), "-o", str(d / ("cpp_lib" + obj))], d),
                ("cpp_harness", cxx + ["-I", str(common), "-c", harness, "-o", str(d / ("harness" + obj))], d),
                ("link", link, d),
            ]
        if arm == "cpp_vtable":
            d = w / arm
            exe = "bench_cpp_vtable%s" % ext
            return [
                ("host_compile", cxx + ["-I", str(common), "-c", "host_impl.cpp", "-o", "host_impl" + obj], d),
                ("cpp_lib", cxx + ["-I", str(common), "-c", str(common / "cpp_lib.cpp"), "-o", str(d / ("cpp_lib" + obj))], d),
                ("cpp_harness", cxx + ["-I", str(common), "-c", "harness.cpp", "-o", "harness" + obj], d),
                ("link", cxx + ["harness" + obj, "host_impl" + obj, "cpp_lib" + obj, "-o", exe], d),
            ]
        if arm == "rust_ffi":
            d = w / arm
            exe = "bench_rust_ffi%s" % ext
            link = cxx + ["harness" + obj, "cpp_lib" + obj, self.staticlib] + libs + ["-o", exe]
            return [
                ("host_compile", [self.a.rustc, "-C", "opt-level=2", "--crate-type", "staticlib",
                                  "--edition", "2021", "host.rs", "-o", self.staticlib], d),
                ("cpp_lib", cxx + ["-I", str(common), "-c", str(common / "cpp_lib.cpp"), "-o", str(d / ("cpp_lib" + obj))], d),
                ("cpp_harness", cxx + ["-I", str(common), "-c", str(common / "harness.cpp"), "-o", str(d / ("harness" + obj))], d),
                ("link", link, d),
            ]
        if arm == "zig":
            d = w / arm
            exe = "bench_zig%s" % ext
            zig_target = "x86_64-linux-gnu" if self.is_linux else "x86_64-windows-msvc"
            zig = [self.a.zig, "build-obj", "host.zig", "-O", "ReleaseFast",
                   "-target", zig_target, "-lc", "-I", "."]
            return [
                ("host_compile", zig, d),
                ("cpp_lib", cxx + ["-I", str(common), "-c", str(common / "cpp_lib.cpp"), "-o", str(d / ("cpp_lib" + obj))], d),
                ("cpp_harness", cxx + ["-I", str(common), "-c", str(common / "harness.cpp"), "-o", str(d / ("harness" + obj))], d),
                ("link", cxx + ["harness" + obj, "cpp_lib" + obj, "host" + obj, "-o", exe], d),
            ]
        raise KeyError(arm)

    def exe_path(self, arm):
        ext = self.ext
        names = {
            "vyn": "bench_vyn" + ext,
            "vcpp": "bench_vcpp" + ext,
            "cpp_vtable": "bench_cpp_vtable" + ext,
            "rust_ffi": "bench_rust_ffi" + ext,
            "rust_cxx": "target/release/bench" + ext,
            "zig": "bench_zig" + ext,
        }
        return self.work / arm / names[arm]

    def clean_arm(self, arm):
        if arm == "rust_cxx":
            return
        clean(self.work / arm, ["*.obj", "*.o", "*.exe", "*.lib", "*.a", "*.vym", "*.pdb"])
        exe = self.exe_path(arm)
        if exe.exists():
            exe.unlink()

    def build_cost_arm(self, arm, reps=5):
        d = self.work / arm
        st = self.steps(arm)
        link_step = st[-1]
        incremental = [(st[0][0], st[0][1], st[0][2]), link_step]
        step_times = {name: [] for name, _, _ in st}
        totals, links, incrs = [], [], []
        for _ in range(reps):
            self.clean_arm(arm)
            total = 0.0
            for name, cmd, cwd in st:
                t, _ = run(cmd, cwd=cwd)
                step_times[name].append(t)
                total += t
            totals.append(total)
        for _ in range(reps):
            t, _ = run(link_step[1], cwd=link_step[2])
            links.append(t)
        for _ in range(reps):
            total = 0.0
            for _, cmd, cwd in incremental:
                t, _ = run(cmd, cwd=cwd)
                total += t
            incrs.append(total)
        exe = self.exe_path(arm)
        return {
            "clean_total_ms": [round(x * 1000.0, 1) for x in totals],
            "steps_ms": {k: [round(x * 1000.0, 1) for x in v] for k, v in step_times.items()},
            "link_only_ms": [round(x * 1000.0, 1) for x in links],
            "incremental_rebuild_link_ms": [round(x * 1000.0, 1) for x in incrs],
            "exe_bytes": exe.stat().st_size,
            "exe_sha256": sha256(exe),
        }

    def build_cost_rust_cxx(self, reps=3):
        d = self.work / "rust_cxx"
        if self.is_linux:
            # Native Linux C++ compiler for cxx-build's bridge translation unit.
            env = {"CXX": self.a.clang, "CC": self.a.clang, "CARGO_TERM_COLOR": "never"}
        else:
            env = {"CXX": "clang-cl", "CC": "clang-cl", "CARGO_TERM_COLOR": "never",
                   "CXXFLAGS": "-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH"}
        cargo = [self.a.cargo] + self.cargo_build
        run([self.a.cargo, "clean"], cwd=d, env=env)
        t_clean, _ = run(cargo, cwd=d, env=env)
        main_rs = d / "src" / "main.rs"
        orig = main_rs.read_text(encoding="utf-8")
        incrs = []
        for i in range(reps):
            main_rs.write_text(orig + "\n// benchmark incremental %d\n" % i, encoding="utf-8")
            t, _ = run(cargo, cwd=d, env=env)
            incrs.append(t)
        main_rs.write_text(orig, encoding="utf-8")
        run(cargo, cwd=d, env=env)
        exe = self.exe_path("rust_cxx")
        return {
            "clean_total_ms": [round(t_clean * 1000.0, 1)],
            "steps_ms": {"cargo_clean_build": [round(t_clean * 1000.0, 1)]},
            "incremental_rebuild_link_ms": [round(x * 1000.0, 1) for x in incrs],
            "note": "clean build is one cargo " + " ".join(self.cargo_build) + "; incremental appends a comment to src/main.rs",
            "exe_bytes": exe.stat().st_size,
            "exe_sha256": sha256(exe),
        }


def median(xs):
    return statistics.median(xs)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--driver", required=True, help="Vyn stage 1 compiler executable")
    ap.add_argument("--runtime", required=True,
                    help="Vyn runtime object (rt.obj on Win64, rt.o on Linux)")
    ap.add_argument("--platform", choices=["auto", "win64", "linux"], default="auto",
                    help="target platform to build for (default: host platform)")
    ap.add_argument("--clang", default="clang++")
    ap.add_argument("--rustc", default="rustc")
    ap.add_argument("--cargo", default="cargo")
    ap.add_argument("--zig", default="zig")
    ap.add_argument("--rounds", type=int, default=7)
    ap.add_argument("--n", default="100000000")
    ap.add_argument("--work", default="")
    ap.add_argument("--out", default="")
    ap.add_argument("--build-reps", type=int, default=5)
    cargo_group = ap.add_mutually_exclusive_group()
    cargo_group.add_argument("--cargo-offline", dest="cargo_mode", action="store_const",
                             const="offline", help="pass --offline to cargo")
    cargo_group.add_argument("--cargo-network", dest="cargo_mode", action="store_const",
                             const="network", help="let cargo fetch the pinned crates")
    ap.set_defaults(cargo_mode="auto")
    args = ap.parse_args()
    if args.platform == "auto":
        if sys.platform.startswith("linux"):
            args.platform = "linux"
        elif os.name == "nt" or sys.platform.startswith("win"):
            args.platform = "win64"
        else:
            ap.error("unsupported host platform %r; pass --platform win64|linux" % sys.platform)
    if args.cargo_mode == "auto":
        # Local Win64 keeps using the registry cache; Linux and CI (CI=true)
        # let cargo fetch the pinned crates.
        args.cargo_mode = "offline" if (args.platform == "win64" and not os.environ.get("CI")) else "network"
    if args.rounds < 5:
        ap.error("--rounds must be at least 5")
    if args.work == "":
        args.work = tempfile.mkdtemp(prefix="vyn_bench_")
        own_work = True
    else:
        pathlib.Path(args.work).mkdir(parents=True, exist_ok=True)
        own_work = False

    b = Builder(args)
    b.prepare()
    meta = {
        "driver": str(pathlib.Path(args.driver).resolve()),
        "driver_sha256": sha256(args.driver),
        "runtime": str(pathlib.Path(args.runtime).resolve()),
        "runtime_sha256": sha256(args.runtime),
        "rounds": args.rounds,
        "n": args.n,
        "platform": args.platform,
        "cargo_mode": args.cargo_mode,
        "work": str(pathlib.Path(args.work).resolve()),
    }
    try:
        _, ver = run([args.driver, "--version"])
        meta["driver_version"] = ver.strip()
    except RuntimeError:
        pass
    print("build cost ...", flush=True)
    cost = {}
    for arm in ARMS:
        if arm == "rust_cxx":
            cost[arm] = b.build_cost_rust_cxx()
        else:
            cost[arm] = b.build_cost_arm(arm, args.build_reps)
        print("  built", arm, cost[arm]["exe_bytes"], "bytes", flush=True)

    exes = {arm: b.exe_path(arm) for arm in ARMS}
    for arm, exe in exes.items():
        if not exe.exists():
            raise RuntimeError("missing executable for %s: %s" % (arm, exe))

    print("runtime (%d rounds x %d arms, n=%s) ..." % (args.rounds, len(ARMS), args.n), flush=True)
    data = {a: {k: [] for k in WORKLOADS} for a in ARMS}
    checks = {a: {k: set() for k in WORKLOADS} for a in ARMS}
    for rnd in range(args.rounds):
        order = ARMS[rnd % len(ARMS):] + ARMS[:rnd % len(ARMS)]
        for arm in order:
            _, out = run([exes[arm], args.n, args.n], high_priority=True)
            w = parse_workloads(out)
            for k, (ms, ck) in w.items():
                data[arm][k].append(ms)
                checks[arm][k].add(ck)
        print("  round %d done" % (rnd + 1), flush=True)

    startup = {a: [] for a in ARMS}
    for rnd in range(9):
        order = ARMS[rnd % len(ARMS):] + ARMS[:rnd % len(ARMS)]
        for arm in order:
            t0 = time.perf_counter()
            run([exes[arm], "0", "0"], high_priority=True)
            startup[arm].append(round((time.perf_counter() - t0) * 1000.0, 3))

    summary = {}
    for arm in ARMS:
        summary[arm] = {}
        for k in WORKLOADS:
            vals = data[arm][k]
            summary[arm][k] = {
                "median_ms": round(median(vals), 3),
                "min_ms": round(min(vals), 3),
                "max_ms": round(max(vals), 3),
                "runs_ms": [round(v, 3) for v in vals],
                "checksums": sorted(checks[arm][k]),
            }
        summary[arm]["ratio_native_host_to_native_cpp"] = round(
            median([data[arm]["native_host"][i] / data[arm]["native_cpp"][i] for i in range(args.rounds)]), 4)
        summary[arm]["ratio_host_to_cpp_to_native_cpp"] = round(
            median([data[arm]["host_to_cpp"][i] / data[arm]["native_cpp"][i] for i in range(args.rounds)]), 4)
        summary[arm]["startup_wall_ms_median"] = round(median(startup[arm]), 3)
        summary[arm]["startup_wall_ms_min"] = round(min(startup[arm]), 3)

    cross = {}
    base = "cpp_vtable"
    cross["vcpp_cpp_to_host_to_cpp_vtable"] = round(median(
        [data["vcpp"]["cpp_to_host"][i] / data[base]["cpp_to_host"][i] for i in range(args.rounds)]), 4)
    cross["vcpp_host_to_cpp_to_cpp_vtable"] = round(median(
        [data["vcpp"]["host_to_cpp"][i] / data[base]["host_to_cpp"][i] for i in range(args.rounds)]), 4)
    cross["rust_ffi_host_to_cpp_to_vyn_c"] = round(median(
        [data["rust_ffi"]["host_to_cpp"][i] / data["vyn"]["host_to_cpp"][i] for i in range(args.rounds)]), 4)
    cross["zig_host_to_cpp_to_vyn_c"] = round(median(
        [data["zig"]["host_to_cpp"][i] / data["vyn"]["host_to_cpp"][i] for i in range(args.rounds)]), 4)

    result = {"_meta": meta, "build": cost, "runtime": summary, "cross_arm_ratios": cross}
    text = json.dumps(result, indent=2)
    if args.out:
        pathlib.Path(args.out).write_text(text, encoding="utf-8")
        print("wrote", args.out)
    else:
        print(text)
    print()
    print("arm        | native_host | native_cpp | host_to_cpp | cpp_to_host | startup | exe bytes")
    for arm in ARMS:
        s = summary[arm]
        print("%-10s | %11.2f | %10.2f | %11.2f | %11.2f | %7.2f | %d" % (
            arm, s["native_host"]["median_ms"], s["native_cpp"]["median_ms"],
            s["host_to_cpp"]["median_ms"], s["cpp_to_host"]["median_ms"],
            s["startup_wall_ms_median"], cost[arm]["exe_bytes"]))
    print("cross-arm ratios:", json.dumps(cross))
    return 0


if __name__ == "__main__":
    sys.exit(main())
