#!/usr/bin/env bash
# selfhost/freeze_golden.sh - Linux port of `selfhost/freeze_golden.ps1`.
#
# Freezes a complete golden tree for the Linux host lane from an explicit
# generator executable (`--oracle` or `$VYN_ORACLE`).  Records, sections,
# exceptions, nondeterministic fixtures and manifest use the same format as
# `check_golden.sh`: length-prefixed binary records with the same path/text
# normalisation.  The default target is `selfhost/golden/linux/`; the Windows
# tree (`selfhost/golden/win64/`) is never selected or replaced.
#
# On Linux there is no retired C++ oracle; `--oracle` may point at a built
# Linux `vyn_selfhost` stage (the frozen behaviour source).  The script never
# runs the C++ tree.
#
# Usage (from the repository root):
#   selfhost/freeze_golden.sh --oracle <stage1>/vyn_selfhost \
#       --runtime <run>/rt.o --vym-dir <run>/std-vym
#   selfhost/freeze_golden.sh --oracle ... --out-dir /tmp/golden --filter 01_*
#   selfhost/freeze_golden.sh --oracle ... --modes lex,ast --filter 01_
#
# Linux only (use selfhost/freeze_golden.ps1 on Windows).  Nothing is written
# outside --out-dir and the per-run temp directory.

set -o pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd "$script_dir/.." && pwd)

fail() {
    printf 'FAILED: %s\n' "$*"
    exit 1
}

usage() {
    cat <<'EOF'
Usage: selfhost/freeze_golden.sh --oracle FILE [options]

  --oracle FILE          generator executable (default: $VYN_ORACLE)
  --out-dir DIR          golden target (default: selfhost/golden/linux)
  --temp-root DIR        scratch parent directory (default: $TMPDIR or /tmp)
  --runtime FILE         runtime object the generator links with (default:
                         $VYNRT_LIB_PATH, then build/rt.o)
  --linker FILE          linker whose path is folded to <CLANG> (default:
                         $VYN_LINKER, then clang++ on PATH)
  --vym-dir DIR          prebuilt .vym interfaces appended to each fixture's -I
  --timeout-sec N        per-process timeout, default 120
  --filter GLOB          keep fixture file names matching GLOB
  --modes LIST           default: lex,tokens,ast,hir,mir,llvm,c,o,run,link
  --parallel N           fixtures run concurrently, 1..5 (default: 5)
  -h, --help             show this help

Linux only.  Use selfhost/freeze_golden.ps1 on Windows.
EOF
}

oracle=""
out_dir=""
temp_root=""
timeout_sec=120
linker=""
runtime=""
vym_dir=""
filter=""
modes="lex,tokens,ast,hir,mir,llvm,c,o,run,link"
parallel=5

while [ $# -gt 0 ]; do
    case "$1" in
        --oracle) [ $# -ge 2 ] || fail "--oracle needs a value"; oracle="$2"; shift 2 ;;
        --oracle=*) oracle="${1#*=}"; shift ;;
        --out-dir) [ $# -ge 2 ] || fail "--out-dir needs a value"; out_dir="$2"; shift 2 ;;
        --out-dir=*) out_dir="${1#*=}"; shift ;;
        --temp-root) [ $# -ge 2 ] || fail "--temp-root needs a value"; temp_root="$2"; shift 2 ;;
        --temp-root=*) temp_root="${1#*=}"; shift ;;
        --runtime) [ $# -ge 2 ] || fail "--runtime needs a value"; runtime="$2"; shift 2 ;;
        --runtime=*) runtime="${1#*=}"; shift ;;
        --linker) [ $# -ge 2 ] || fail "--linker needs a value"; linker="$2"; shift 2 ;;
        --linker=*) linker="${1#*=}"; shift ;;
        --vym-dir) [ $# -ge 2 ] || fail "--vym-dir needs a value"; vym_dir="$2"; shift 2 ;;
        --vym-dir=*) vym_dir="${1#*=}"; shift ;;
        --timeout-sec) [ $# -ge 2 ] || fail "--timeout-sec needs a value"; timeout_sec="$2"; shift 2 ;;
        --timeout-sec=*) timeout_sec="${1#*=}"; shift ;;
        --filter) [ $# -ge 2 ] || fail "--filter needs a value"; filter="$2"; shift 2 ;;
        --filter=*) filter="${1#*=}"; shift ;;
        --modes) [ $# -ge 2 ] || fail "--modes needs a value"; modes="$2"; shift 2 ;;
        --modes=*) modes="${1#*=}"; shift ;;
        --parallel) [ $# -ge 2 ] || fail "--parallel needs a value"; parallel="$2"; shift 2 ;;
        --parallel=*) parallel="${1#*=}"; shift ;;
        -h|--help) usage; exit 0 ;;
        *) fail "unknown option: $1 (try --help)" ;;
    esac
done

if [[ ! "$parallel" =~ ^[1-5]$ ]]; then
    fail "--parallel must be between 1 and 5 (default 5; 8 GB RAM limit)"
fi
if [[ ! "$timeout_sec" =~ ^[0-9]+$ ]] || [ "$timeout_sec" -lt 1 ]; then
    fail "--timeout-sec must be a positive integer"
fi

if [ "$(uname -s 2>/dev/null)" != "Linux" ]; then
    fail "selfhost/freeze_golden.sh supports Linux only (use selfhost/freeze_golden.ps1 on Windows)"
fi
host_platform="linux"

command -v python3 >/dev/null 2>&1 || fail "python3 is required to decode length-prefixed golden records"

cd "$repo" || fail "cannot enter repository: $repo"

if [ -z "$oracle" ]; then
    oracle="${VYN_ORACLE:-}"
fi
if [ -z "$oracle" ]; then
    fail "re-freezing needs a generator: pass --oracle <vyn_selfhost> or set VYN_ORACLE"
fi
if [ ! -f "$oracle" ]; then
    fail "oracle not found: $oracle"
fi
oracle_path=$(cd "$(dirname "$oracle")" && pwd -P)/$(basename "$oracle")
oracle_sha=$(sha256sum "$oracle_path" | awk '{ print toupper($1) }')

target="$out_dir"
if [ -z "$target" ]; then
    target="$repo/selfhost/golden/$host_platform"
elif [[ "$target" != /* ]]; then
    target="$repo/$target"
fi
target_parent=$(dirname "$target")
mkdir -p "$target_parent" || fail "cannot create target parent: $target_parent"
target_parent=$(cd "$target_parent" && pwd -P)
target="$target_parent/$(basename "$target")"
if [ -d "$target" ]; then
    if [ -f "$target/manifest.txt" ]; then
        old_platform=$(awk -F= '$1=="platform" { sub(/^[^=]*=/, ""); print; exit }' "$target/manifest.txt" | tr -d '\r')
        if [ "$old_platform" != "$host_platform" ]; then
            fail "golden platform mismatch: target is '$old_platform', host is '$host_platform' ($target)"
        fi
    elif [ -n "$(ls -A "$target" 2>/dev/null)" ]; then
        fail "target exists without a manifest.txt: $target"
    fi
fi
stage="${target}.tmp"
rm -rf "$stage"
mkdir -p "$stage" || fail "cannot create staging tree: $stage"

if [ -z "$temp_root" ]; then
    temp_root="${TMPDIR:-/tmp}"
fi
mkdir -p "$temp_root" || fail "cannot create temp root: $temp_root"
temp_base=$(cd "$temp_root" && pwd -P)
stamp=$(date +%Y%m%d_%H%M%S_%3N 2>/dev/null || date +%Y%m%d_%H%M%S)
work=$(mktemp -d "$temp_base/h93golden_${stamp}_$$_XXXXXX") || fail "cannot create run directory under $temp_base"
work=$(cd "$work" && pwd -P)
printf 'run directory: %s\n' "$work"
printf 'golden target: %s\n' "$target"

declare -A mode_set=()
IFS=',' read -r -a mode_list <<< "$modes"
for m in "${mode_list[@]}"; do
    m=$(printf '%s' "$m" | tr -d '[:space:]')
    if [ -n "$m" ]; then
        mode_set["$m"]=1
    fi
done

# --- runtime / linker normalisation ------------------------------------------
default_rt="$repo/build/rt.o"
rt_used="$runtime"
if [ -z "$rt_used" ]; then
    rt_used="${VYNRT_LIB_PATH:-}"
fi
if [ -z "$rt_used" ] && [ -f "$default_rt" ]; then
    rt_used="$default_rt"
fi
if [ -n "$rt_used" ]; then
    if [ -f "$rt_used" ]; then
        rt_used=$(cd "$(dirname "$rt_used")" && pwd -P)/$(basename "$rt_used")
    fi
    export VYNRT_LIB_PATH="$rt_used"
fi

linker_path="$linker"
if [ -z "$linker_path" ]; then
    linker_path="${VYN_LINKER:-}"
fi
if [ -z "$linker_path" ]; then
    linker_path=$(command -v clang++ 2>/dev/null || true)
fi

declare -a rt_paths=()
declare -a clang_paths=()
if [ -n "$rt_used" ]; then
    rt_paths+=("$rt_used" "${rt_used//\\//}")
fi
if [ -n "$linker_path" ]; then
    clang_paths+=("$linker_path" "${linker_path//\\//}")
    # W2: the driver prefers ld.lld when one is installed; golden records were
    # frozen with the compiler driver, so pin VYN_LINKER to the same linker.
    export VYN_LINKER="$linker_path"
fi

if [ -n "$vym_dir" ]; then
    if [[ "$vym_dir" != /* ]]; then
        vym_dir="$repo/$vym_dir"
    fi
    if [ -d "$vym_dir" ]; then
        vym_dir=$(cd "$vym_dir" && pwd -P)
    fi
fi

# --- corpus -------------------------------------------------------------------
mapfile -t all < <(find selfhost/corpus -type f -name '*.vyn' -printf 'selfhost/corpus/%P\n' | LC_ALL=C sort)
if [ -n "$filter" ]; then
    filtered=()
    shopt -s nocasematch
    for rel in "${all[@]}"; do
        leaf="${rel##*/}"
        if [[ "$leaf" == $filter ]]; then
            filtered+=("$rel")
        fi
    done
    shopt -u nocasematch
    all=("${filtered[@]}")
fi
if [ "${#all[@]}" -eq 0 ]; then
    fail "no fixtures matched"
fi

interp_fixtures=()
link_fixtures=()
for rel in "${all[@]}"; do
    case "$rel" in
        selfhost/corpus/interp/*) interp_fixtures+=("$rel") ;;
    esac
    case "$rel" in
        selfhost/corpus/codegen/*) link_fixtures+=("$rel") ;;
    esac
done

# --- embedded binary-record helper -------------------------------------------
helper_py="$work/_freeze_helper.py"
cat > "$helper_py" <<'PY'
import argparse
import hashlib
import os
import re
import sys

ROOT_BS = re.compile(r'(?<=[A-Za-z0-9_.>])\\(?=[A-Za-z0-9_.-]+\.(?:vym|obj|o|exe)\b)')


def readb(path):
    if not path or not os.path.isfile(path):
        return b''
    with open(path, 'rb') as f:
        return f.read()


def normalize(data, root, rt_paths, clang_paths):
    if not data:
        return b''
    s = data.decode('latin-1')
    if root:
        s = s.replace(root, '<OUT>')
        s = s.replace(root.replace('\\', '/'), '<OUT>')
    for p in rt_paths:
        if p:
            s = s.replace(p, '<RT>')
    for p in clang_paths:
        if p:
            s = s.replace(p, '<CLANG>')
    s = s.replace(' -Wl,/Brepro', '')
    s = ROOT_BS.sub('/', s)
    s = s.replace('out.obj', '<OBJ>')
    s = s.replace('out.o', '<OBJ>')
    s = s.replace('app__tmp.obj', '<TMPOBJ>')
    s = s.replace('app__tmp.o', '<TMPOBJ>')
    s = s.replace('<OUT>/app.exe', '<EXE>')
    s = s.replace('<OUT>/app', '<EXE>')
    s = s.replace('\r\n', '\n')
    if s.endswith('\n'):
        s = s[:-1]
    return (s + '\n').encode('latin-1')


def append_rec(path, key, exit_code, data):
    parent = os.path.dirname(path)
    if parent:
        os.makedirs(parent, exist_ok=True)
    hdr = ('@@ %s %d %d\n' % (key, len(data), exit_code)).encode('utf-8')
    with open(path, 'ab') as f:
        f.write(hdr)
        f.write(data)


def append_text(path, text):
    parent = os.path.dirname(path)
    if parent:
        os.makedirs(parent, exist_ok=True)
    with open(path, 'ab') as f:
        f.write(text.encode('utf-8'))


def read_jobs(path):
    jobs = []
    if not os.path.isfile(path):
        return jobs
    with open(path, 'r', encoding='utf-8') as f:
        for line in f:
            line = line.rstrip('\n')
            if line.endswith('\r'):
                line = line[:-1]
            if not line:
                continue
            rel, d, ex = line.split('\t')
            jobs.append((rel, d, int(ex)))
    return jobs


def sha_file(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        while True:
            chunk = f.read(1 << 20)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest().upper()


def sha_info(path):
    if not os.path.isfile(path):
        return '-', 0
    return sha_file(path), os.path.getsize(path)


def list_files(cwd):
    out = []
    if not os.path.isdir(cwd):
        return out
    for root, dirs, files in os.walk(cwd):
        dirs.sort()
        files.sort()
        for fn in files:
            full = os.path.join(root, fn)
            name = os.path.relpath(full, cwd).replace(os.sep, '/')
            out.append((name, full))
    out.sort(key=lambda x: x[0])
    return out


def cmd_dump(args):
    for rel, d, ex in read_jobs(args.jobs_file):
        data = readb(os.path.join(d, 'capture.txt'))
        text = normalize(data, d, args.rt_path, args.clang_path)
        append_rec(args.record, rel, ex, text)
        if ex < 0:
            value = (ex & 0xFFFFFFFF)
            line = '%s|%s|oracle crash %d (0x%08X); port must not crash\n' % (
                args.mode, rel, ex, value)
            append_text(args.exceptions_file, line)


def cmd_c(args):
    for rel, d, ex in read_jobs(args.jobs_file):
        data = readb(os.path.join(d, 'capture.txt'))
        text = normalize(data, d, args.rt_path, args.clang_path)
        append_rec(args.record, rel, ex, text)
        osha, osize = sha_info(os.path.join(d, 'out.o'))
        vsha, vsize = sha_info(os.path.join(d, 'out.vym'))
        append_text(args.tsv, '%s\t%s\t%d\t%s\t%d\n' % (rel, osha, osize, vsha, vsize))


def cmd_o(args):
    for rel, d, ex in read_jobs(args.jobs_file):
        data = readb(os.path.join(d, 'capture.txt'))
        text = normalize(data, d, args.rt_path, args.clang_path)
        append_rec(args.record, rel, ex, text)
        psha, psize = sha_info(os.path.join(d, 'out.i'))
        append_text(args.tsv, '%s\t%s\t%d\n' % (rel, psha, psize))


def cmd_run(args):
    for rel, d, ex in read_jobs(args.jobs_file):
        append_rec(args.stdout, rel, ex, readb(os.path.join(d, 'i.out')))
        append_rec(args.stderr, rel, ex, readb(os.path.join(d, 'i.err')))


def cmd_link(args):
    for rel, d, ex in read_jobs(args.jobs_file):
        data = readb(os.path.join(d, 'capture.txt'))
        diag = normalize(data, d, args.rt_path, args.clang_path)
        append_rec(args.diag, rel, ex, diag)
        exe = os.path.join(d, 'app')
        if ex == 0:
            if not os.path.isfile(exe):
                raise RuntimeError('link succeeded without an executable: ' + rel)
            try:
                with open(os.path.join(d, 'exec1.exit'), 'r', encoding='ascii') as f:
                    e1 = int(f.read().strip())
                with open(os.path.join(d, 'exec2.exit'), 'r', encoding='ascii') as f:
                    e2 = int(f.read().strip())
            except Exception as exc:
                raise RuntimeError('missing run status for %s: %s' % (rel, exc))
            out1 = readb(os.path.join(d, 'l1.out'))
            out2 = readb(os.path.join(d, 'l2.out'))
            err1 = readb(os.path.join(d, 'l1.err'))
            err2 = readb(os.path.join(d, 'l2.err'))
            files1 = list_files(os.path.join(d, 'exec_1'))
            files2 = list_files(os.path.join(d, 'exec_2'))
            same = (e1 == e2 and out1 == out2 and err1 == err2)
            if same:
                if len(files1) != len(files2):
                    same = False
                else:
                    map2 = dict(files2)
                    for name, full in files1:
                        if name not in map2 or sha_file(full) != sha_file(map2[name]):
                            same = False
                            break
            if not same:
                append_text(args.nondet_file, rel + '\n')
            else:
                append_rec(args.stdout, rel, e1, out1)
                append_rec(args.stderr, rel, e1, err1)
                for name, full in files1:
                    append_rec(args.sideeffects, rel + '|' + name, 0, readb(full))
        elif os.path.isfile(exe):
            raise RuntimeError('link failed but left an executable: ' + rel)


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest='cmd', required=True)

    def add_common(p):
        p.add_argument('--rt-path', action='append', default=[])
        p.add_argument('--clang-path', action='append', default=[])
        p.add_argument('--jobs-file', required=True)

    p = sub.add_parser('dump')
    p.add_argument('--mode', required=True)
    p.add_argument('--record', required=True)
    p.add_argument('--exceptions-file', required=True)
    add_common(p)

    p = sub.add_parser('c')
    p.add_argument('--record', required=True)
    p.add_argument('--tsv', required=True)
    add_common(p)

    p = sub.add_parser('o')
    p.add_argument('--record', required=True)
    p.add_argument('--tsv', required=True)
    add_common(p)

    p = sub.add_parser('run')
    p.add_argument('--stdout', required=True)
    p.add_argument('--stderr', required=True)
    add_common(p)

    p = sub.add_parser('link')
    p.add_argument('--diag', required=True)
    p.add_argument('--stdout', required=True)
    p.add_argument('--stderr', required=True)
    p.add_argument('--sideeffects', required=True)
    p.add_argument('--nondet-file', required=True)
    add_common(p)

    args = ap.parse_args()
    try:
        if args.cmd == 'dump':
            cmd_dump(args)
        elif args.cmd == 'c':
            cmd_c(args)
        elif args.cmd == 'o':
            cmd_o(args)
        elif args.cmd == 'run':
            cmd_run(args)
        elif args.cmd == 'link':
            cmd_link(args)
    except Exception as exc:
        print('FAILED: ' + str(exc))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
PY

helper_common=()
for p in "${rt_paths[@]}"; do
    helper_common+=(--rt-path "$p")
done
for p in "${clang_paths[@]}"; do
    helper_common+=(--clang-path "$p")
done

# --- driver invocation helpers ------------------------------------------------
build_args() {
    ARGS=()
    local mode="$1" rel="$2" out1="$3" dir
    dir=$(dirname -- "$rel")
    case "$mode" in
        lex|tokens|ast|hir|mir|llvm)
            ARGS=("--$mode" "$rel" "-I" "$dir")
            if [ -n "$vym_dir" ]; then ARGS+=("-I" "$vym_dir"); fi
            ;;
        c)
            ARGS=("$rel" "-I" "$dir")
            if [ -n "$vym_dir" ]; then ARGS+=("-I" "$vym_dir"); fi
            ARGS+=("-c" "-o" "$out1")
            ;;
        o)
            ARGS=("$rel" "-I" "$dir")
            if [ -n "$vym_dir" ]; then ARGS+=("-I" "$vym_dir"); fi
            ARGS+=("-o" "$out1")
            ;;
        run)
            ARGS=("--run" "$rel")
            ;;
        link)
            ARGS=("$rel" "-I" "$dir")
            if [ -n "$vym_dir" ]; then ARGS+=("-I" "$vym_dir"); fi
            ARGS+=("-o" "$out1")
            ;;
    esac
}

run_merged_capture() { # cap tmp exe args...
    local cap="$1" tmp="$2" exe="$3"
    shift 3
    ( cd "$repo" && TEMP="$tmp" TMP="$tmp" \
        timeout -k 2 "$timeout_sec" "$exe" "$@" >"$cap" 2>&1 )
}

run_separate_capture() { # wd tmp out err exe args...
    local wd="$1" tmp="$2" out="$3" err="$4" exe="$5"
    shift 5
    mkdir -p "$wd" || return 1
    ( cd "$wd" && TEMP="$tmp" TMP="$tmp" \
        timeout -k 2 "$timeout_sec" "$exe" "$@" >"$out" 2>"$err" </dev/null )
}

worker_dump() { # rel dir mode
    local rel="$1" dir="$2" mode="$3"
    local tmp="$dir/tmp" cap="$dir/capture.txt" code
    mkdir -p "$dir" "$tmp" || return 1
    build_args "$mode" "$rel" ""
    run_merged_capture "$cap" "$tmp" "$oracle_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_c() { # rel dir
    local rel="$1" dir="$2"
    local tmp="$dir/tmp" cap="$dir/capture.txt" obj="$dir/out.o" vym="$dir/out.vym" code
    mkdir -p "$dir" "$tmp" || return 1
    rm -f "$obj" "$vym"
    build_args c "$rel" "$obj"
    run_merged_capture "$cap" "$tmp" "$oracle_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_o() { # rel dir
    local rel="$1" dir="$2"
    local tmp="$dir/tmp" cap="$dir/capture.txt" pre="$dir/out.i" code
    mkdir -p "$dir" "$tmp" || return 1
    rm -f "$pre"
    build_args o "$rel" "$pre"
    run_merged_capture "$cap" "$tmp" "$oracle_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_run() { # rel dir
    local rel="$1" dir="$2"
    local tmp="$dir/tmp" rwd="$dir/run" out="$dir/i.out" err="$dir/i.err" code
    mkdir -p "$dir" "$tmp" "$rwd" || return 1
    build_args run "$rel" ""
    run_separate_capture "$rwd" "$tmp" "$out" "$err" "$oracle_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_link() { # rel dir
    local rel="$1" dir="$2"
    local tmp="$dir/tmp" cap="$dir/capture.txt" exe="$dir/app" code rc
    mkdir -p "$dir" "$tmp" || return 1
    rm -f "$exe"
    build_args link "$rel" "$exe"
    run_merged_capture "$cap" "$tmp" "$oracle_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
    if [ "$code" -eq 0 ] && [ -f "$exe" ]; then
        run_separate_capture "$dir/exec_1" "$tmp" "$dir/l1.out" "$dir/l1.err" "$exe"
        rc=$?
        printf '%s\n' "$rc" > "$dir/exec1.exit"
        run_separate_capture "$dir/exec_2" "$tmp" "$dir/l2.out" "$dir/l2.err" "$exe"
        rc=$?
        printf '%s\n' "$rc" > "$dir/exec2.exit"
    fi
}

# --- worker pool --------------------------------------------------------------
RUN_ACTIVE=0
RUN_DONE=0
RUN_TOTAL=0

spawn_job() {
    "$@" &
    RUN_ACTIVE=$((RUN_ACTIVE + 1))
    if [ "$RUN_ACTIVE" -ge "$parallel" ]; then
        wait -n 2>/dev/null || true
        RUN_ACTIVE=$((RUN_ACTIVE - 1))
        RUN_DONE=$((RUN_DONE + 1))
        if [ $((RUN_DONE % 200)) -eq 0 ]; then
            printf '       %s / %s\n' "$RUN_DONE" "$RUN_TOTAL"
        fi
    fi
}

finish_jobs() {
    wait 2>/dev/null || true
    RUN_ACTIVE=0
}

read_exit_or_fail() { # path rel
    local f="$1" rel="$2" v
    if [ ! -s "$f" ]; then
        fail "worker did not record an exit status for $rel ($f)"
    fi
    v=$(<"$f")
    v="${v//$'\r'/}"
    v="${v//$'\n'/}"
    if [[ ! "$v" =~ ^-?[0-9]+$ ]]; then
        fail "invalid exit status for $rel: $v"
    fi
    printf '%s' "$v"
}

# --- 1. dump modes ------------------------------------------------------------
for mode in lex tokens ast hir mir llvm; do
    if [ -z "${mode_set[$mode]:-}" ]; then continue; fi
    printf '[dump] --%s over %s fixtures ...\n' "$mode" "${#all[@]}"
    RUN_TOTAL=${#all[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${all[@]}"; do
        spawn_job worker_dump "$rel" "$work/${mode}_j$idx" "$mode"
        idx=$((idx + 1))
    done
    finish_jobs
    jobs_file="$work/${mode}.jobs"
    : > "$jobs_file"
    idx=0
    for rel in "${all[@]}"; do
        dir="$work/${mode}_j$idx"
        exit_code=$(read_exit_or_fail "$dir/exit" "$rel") || exit 1
        printf '%s\t%s\t%s\n' "$rel" "$dir" "$exit_code" >> "$jobs_file"
        idx=$((idx + 1))
    done
    python3 "$helper_py" dump --mode "$mode" \
        --record "$stage/dump/$mode.txt" \
        --exceptions-file "$work/exceptions.lines" \
        --jobs-file "$jobs_file" "${helper_common[@]}" \
        || exit 1
done

# --- 2. -c: merged output + object/.vym hashes --------------------------------
if [ -n "${mode_set[c]:-}" ]; then
    printf '[c] -c over %s fixtures ...\n' "${#all[@]}"
    RUN_TOTAL=${#all[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${all[@]}"; do
        spawn_job worker_c "$rel" "$work/c_j$idx"
        idx=$((idx + 1))
    done
    finish_jobs
    jobs_file="$work/c.jobs"
    : > "$jobs_file"
    idx=0
    for rel in "${all[@]}"; do
        dir="$work/c_j$idx"
        exit_code=$(read_exit_or_fail "$dir/exit" "$rel") || exit 1
        printf '%s\t%s\t%s\n' "$rel" "$dir" "$exit_code" >> "$jobs_file"
        idx=$((idx + 1))
    done
    python3 "$helper_py" c --record "$stage/compile/c.txt" \
        --tsv "$stage/compile/objects.tsv" --jobs-file "$jobs_file" \
        "${helper_common[@]}" || exit 1
fi

# --- 3. -o *.i: merged output + preprocessed file hash ------------------------
if [ -n "${mode_set[o]:-}" ]; then
    printf '[o] -o *.i over %s fixtures ...\n' "${#all[@]}"
    RUN_TOTAL=${#all[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${all[@]}"; do
        spawn_job worker_o "$rel" "$work/o_j$idx"
        idx=$((idx + 1))
    done
    finish_jobs
    jobs_file="$work/o.jobs"
    : > "$jobs_file"
    idx=0
    for rel in "${all[@]}"; do
        dir="$work/o_j$idx"
        exit_code=$(read_exit_or_fail "$dir/exit" "$rel") || exit 1
        printf '%s\t%s\t%s\n' "$rel" "$dir" "$exit_code" >> "$jobs_file"
        idx=$((idx + 1))
    done
    python3 "$helper_py" o --record "$stage/compile/o.txt" \
        --tsv "$stage/compile/preproc.tsv" --jobs-file "$jobs_file" \
        "${helper_common[@]}" || exit 1
fi

# --- 4. --run: raw stdout/stderr/exit of the interpreter -----------------------
if [ -n "${mode_set[run]:-}" ]; then
    printf '[run] --run over %s fixtures ...\n' "${#interp_fixtures[@]}"
    RUN_TOTAL=${#interp_fixtures[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${interp_fixtures[@]}"; do
        spawn_job worker_run "$rel" "$work/run_j$idx"
        idx=$((idx + 1))
    done
    finish_jobs
    jobs_file="$work/run.jobs"
    : > "$jobs_file"
    idx=0
    for rel in "${interp_fixtures[@]}"; do
        dir="$work/run_j$idx"
        exit_code=$(read_exit_or_fail "$dir/exit" "$rel") || exit 1
        printf '%s\t%s\t%s\n' "$rel" "$dir" "$exit_code" >> "$jobs_file"
        idx=$((idx + 1))
    done
    python3 "$helper_py" run --stdout "$stage/interp/stdout.txt" \
        --stderr "$stage/interp/stderr.txt" --jobs-file "$jobs_file" \
        "${helper_common[@]}" || exit 1
fi

# --- 5. link + run ------------------------------------------------------------
nondet_file="$work/nondet.lines"
: > "$nondet_file"
if [ -n "${mode_set[link]:-}" ]; then
    printf '[link] link + run over %s fixtures ...\n' "${#link_fixtures[@]}"
    RUN_TOTAL=${#link_fixtures[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${link_fixtures[@]}"; do
        spawn_job worker_link "$rel" "$work/link_j$idx"
        idx=$((idx + 1))
    done
    finish_jobs
    jobs_file="$work/link.jobs"
    : > "$jobs_file"
    idx=0
    for rel in "${link_fixtures[@]}"; do
        dir="$work/link_j$idx"
        exit_code=$(read_exit_or_fail "$dir/exit" "$rel") || exit 1
        printf '%s\t%s\t%s\n' "$rel" "$dir" "$exit_code" >> "$jobs_file"
        idx=$((idx + 1))
    done
    python3 "$helper_py" link --diag "$stage/link/diag.txt" \
        --stdout "$stage/link/stdout.txt" --stderr "$stage/link/stderr.txt" \
        --sideeffects "$stage/link/sideeffects.txt" \
        --nondet-file "$nondet_file" --jobs-file "$jobs_file" \
        "${helper_common[@]}" || exit 1
    mkdir -p "$stage/link"
    LC_ALL=C sort -u "$nondet_file" > "$stage/link/nondet.txt" \
        || fail "cannot write link/nondet.txt"
fi

# --- 6. corpus / exceptions / manifest ---------------------------------------
{
    for rel in "${all[@]}"; do printf '%s\n' "$rel"; done
} > "$stage/corpus.txt" || fail "cannot write corpus.txt"

{
    printf '# mode|fixture|reason - oracle crash records (no reference output).\n'
    if [ -s "$work/exceptions.lines" ]; then
        LC_ALL=C sort -u "$work/exceptions.lines"
    fi
} > "$stage/exceptions.txt" || fail "cannot write exceptions.txt"

nondet_count=0
if [ -f "$stage/link/nondet.txt" ]; then
    nondet_count=$(wc -l < "$stage/link/nondet.txt" | tr -d '[:space:]')
fi

if [ -f "$rt_used" ]; then
    runtime_sha=$(sha256sum "$rt_used" | awk '{ print toupper($1) }')
    runtime_size=$(stat -c '%s' "$rt_used")
else
    runtime_sha="-"
    runtime_size=0
fi

{
    printf 'format=1\n'
    printf 'platform=%s\n' "$host_platform"
    printf 'fixtures=%s\n' "${#all[@]}"
    printf 'modes=%s\n' "$modes"
    printf 'interp_fixtures=%s\n' "${#interp_fixtures[@]}"
    printf 'link_fixtures=%s\n' "${#link_fixtures[@]}"
    printf 'nondet=%s\n' "$nondet_count"
    printf 'oracle_sha256=%s\n' "$oracle_sha"
    printf 'runtime_sha256=%s\n' "$runtime_sha"
    printf 'runtime_size=%s\n' "$runtime_size"
    printf 'note=dump text is CRLF-normalized; objects, preprocessed files and run output are byte-exact\n'
} > "$stage/manifest.txt" || fail "cannot write manifest.txt"

# --- 7. swap the staging tree into place --------------------------------------
rm -rf "$target" || fail "cannot remove old target: $target"
mv "$stage" "$target" || fail "cannot move staging tree into place: $target"

rm -rf "$work"
total_bytes=$(find "$target" -type f -printf '%s\n' | awk '{ s += $1 } END { printf "%d", s }')
printf 'frozen: %s fixtures, %s bytes -> %s\n' "${#all[@]}" "$total_bytes" "$target"
printf 'oracle: %s\n' "$oracle_sha"
printf '%s\n' 'GOLDEN FROZEN'
exit 0
