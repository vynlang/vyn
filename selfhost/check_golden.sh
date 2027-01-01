#!/usr/bin/env bash
# selfhost/check_golden.sh - O5.5/Hecate: oracle-free parity gate on Linux.
#
# Bash port of `selfhost/check_golden.ps1`.  It compares a built Linux
# `vyn_selfhost` against the frozen baseline in `selfhost/golden/<platform>`
# (default `selfhost/golden` resolves to the host lane).  The manifest carries
# `platform=linux` and the gate refuses a tree frozen for another platform, so
# the Windows baseline can never be compared against or overwritten by a Linux
# run.
#
# Sections (all enabled by default, --modes limits them):
#
#   lex, tokens, ast, hir, mir, llvm   dump text + exit status, every fixture
#   c                                   -c object/.vym SHA-256 + merged output + exit
#   o                                   -o *.i file SHA-256 + merged output + exit
#   run                                 --run raw stdout/stderr + exit (interp corpus)
#   link                                link diagnostics (<OUT>/<RT>/<OBJ>/... token
#                                       normalized) + the executable's stdout/stderr/
#                                       exit/side-effect files
#
# `golden/<platform>/exceptions.txt` lists records whose oracle run crashed
# (there is no reference output); the gate only requires that the port does not
# reproduce the crash on them.
#
# `check_golden.ps1` uses PowerShell's `ForEach-Object -Parallel`; this port
# uses Bash background jobs with the same 5-worker ceiling (8 GB machine limit).
#
# Length-prefixed golden records are binary, so `python3` (stdlib only) decodes
# and compares them; the harness itself is Bash + coreutils + timeout.
#
# Usage (from the repository root):
#   selfhost/check_golden.sh --driver /path/vyn_selfhost
#   selfhost/check_golden.sh --driver ... --runtime /path/rt.o --vym-dir /path/std-vym
#   selfhost/check_golden.sh --driver ... --modes lex,ast --filter '01_*'
#   selfhost/check_golden.sh --driver ... --golden /tmp/golden --parallel 1
#
# Linux-only (`selfhost/check_golden.ps1` on Windows).  Exit 0 iff every
# selected check matches the frozen baseline.

set -o pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd "$script_dir/.." && pwd)

fail() {
    printf 'FAILED: %s\n' "$*"
    exit 1
}

usage() {
    cat <<'EOF'
Usage: selfhost/check_golden.sh --driver FILE [options]

  --driver FILE          built vyn_selfhost compiler (required)
  --golden DIR           golden root (default: selfhost/golden; resolves to
                         <root>/<host platform>)
  --temp-root DIR        per-run scratch directory (default: $TMPDIR or /tmp)
  --runtime FILE         runtime object the driver links with (default:
                         $VYNRT_LIB_PATH)
  --linker FILE          linker whose path is folded to <CLANG> (default:
                         $VYN_LINKER, then clang++ on PATH)
  --vym-dir DIR          prebuilt .vym interfaces appended to each fixture's -I
  --timeout-sec N        per-process timeout, default 120
  --modes LIST           default: lex,tokens,ast,hir,mir,llvm,c,o,run,link
  --filter GLOB          keep fixture file names matching GLOB
  --max-report N         mismatches described per section (default: 10)
  --parallel N           fixtures run concurrently, 1..5 (default: 5)
  -h, --help             show this help

Linux only.  Use selfhost/check_golden.ps1 on Windows.
EOF
}

driver=""
golden="selfhost/golden"
temp_root=""
runtime=""
linker=""
vym_dir=""
timeout_sec=120
modes="lex,tokens,ast,hir,mir,llvm,c,o,run,link"
filter=""
max_report=10
parallel=5

while [ $# -gt 0 ]; do
    case "$1" in
        --driver) [ $# -ge 2 ] || fail "--driver needs a value"; driver="$2"; shift 2 ;;
        --driver=*) driver="${1#*=}"; shift ;;
        --golden) [ $# -ge 2 ] || fail "--golden needs a value"; golden="$2"; shift 2 ;;
        --golden=*) golden="${1#*=}"; shift ;;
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
        --modes) [ $# -ge 2 ] || fail "--modes needs a value"; modes="$2"; shift 2 ;;
        --modes=*) modes="${1#*=}"; shift ;;
        --filter) [ $# -ge 2 ] || fail "--filter needs a value"; filter="$2"; shift 2 ;;
        --filter=*) filter="${1#*=}"; shift ;;
        --max-report) [ $# -ge 2 ] || fail "--max-report needs a value"; max_report="$2"; shift 2 ;;
        --max-report=*) max_report="${1#*=}"; shift ;;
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
if [[ ! "$max_report" =~ ^[0-9]+$ ]]; then
    fail "--max-report must be a non-negative integer"
fi

if [ "$(uname -s 2>/dev/null)" != "Linux" ]; then
    fail "selfhost/check_golden.sh supports Linux only (use selfhost/check_golden.ps1 on Windows)"
fi
host_platform="linux"

command -v python3 >/dev/null 2>&1 || fail "python3 is required to decode length-prefixed golden records"

if [ -z "$driver" ]; then
    fail "--driver is required"
fi
if [ ! -f "$driver" ]; then
    fail "driver not found: $driver"
fi
driver_path=$(cd "$(dirname "$driver")" && pwd -P)/$(basename "$driver")

golden_root="$golden"
if [[ "$golden_root" != /* ]]; then
    golden_root="$repo/$golden_root"
fi
if [ ! -d "$golden_root" ]; then
    fail "golden tree not found: $golden_root"
fi
golden_root=$(cd "$golden_root" && pwd -P)

# Hecate: the golden root holds one complete tree per platform (win64/ and
# linux/).  An explicit tree with its own manifest.txt is also accepted, but
# its `platform=` key must match the host.
golden_dir="$golden_root"
if [ ! -f "$golden_dir/manifest.txt" ]; then
    golden_dir="$golden_root/$host_platform"
fi
manifest_path="$golden_dir/manifest.txt"
if [ ! -f "$manifest_path" ]; then
    fail "no golden tree for host platform '$host_platform': $manifest_path"
fi

manifest_get() {
    awk -F= -v k="$1" '$1==k { sub(/^[^=]*=/, ""); print; exit }' "$manifest_path" 2>/dev/null |
        tr -d '\r'
}

manifest_format=$(manifest_get format)
if [ "$manifest_format" != "1" ]; then
    fail "unsupported golden format: $manifest_format"
fi
if ! grep -q '^platform=' "$manifest_path"; then
    fail "golden manifest has no platform= key: $manifest_path"
fi
manifest_platform=$(manifest_get platform)
if [ "$manifest_platform" != "$host_platform" ]; then
    fail "golden platform mismatch: tree is '$manifest_platform', host is '$host_platform' ($golden_dir)"
fi

corpus_path="$golden_dir/corpus.txt"
if [ ! -f "$corpus_path" ]; then
    fail "corpus.txt missing from the golden tree"
fi

fixtures=()
while IFS= read -r rel || [ -n "$rel" ]; do
    rel="${rel%$'\r'}"
    [ -n "$rel" ] || continue
    if [ -n "$filter" ]; then
        leaf="${rel##*/}"
        if ! ( shopt -s nocasematch; [[ "$leaf" == $filter ]] ); then
            continue
        fi
    fi
    fixtures+=("$rel")
done < "$corpus_path"
if [ "${#fixtures[@]}" -eq 0 ]; then
    fail "no fixtures matched"
fi

declare -A mode_set=()
IFS=',' read -r -a mode_list <<< "$modes"
for m in "${mode_list[@]}"; do
    m=$(printf '%s' "$m" | tr -d '[:space:]')
    if [ -n "$m" ]; then
        mode_set["$m"]=1
    fi
done

# Runtime object: --runtime, then $VYNRT_LIB_PATH.  The driver reads
# VYNRT_LIB_PATH; the path is folded to <RT> in diagnostics.
rt_used="$runtime"
if [ -z "$rt_used" ]; then
    rt_used="${VYNRT_LIB_PATH:-}"
fi
if [ -n "$rt_used" ]; then
    if [ -f "$rt_used" ]; then
        rt_used=$(cd "$(dirname "$rt_used")" && pwd -P)/$(basename "$rt_used")
    fi
    export VYNRT_LIB_PATH="$rt_used"
    if [ -f "$rt_used" ]; then
        want_rt=$(manifest_get runtime_sha256)
        if [ -n "$want_rt" ] && [ "$want_rt" != "-" ]; then
            have_rt=$(sha256sum "$rt_used" | awk '{ print toupper($1) }')
            want_rt_upper=$(printf '%s' "$want_rt" | tr '[:lower:]' '[:upper:]')
            if [ "$have_rt" != "$want_rt_upper" ]; then
                printf 'warning: runtime differs from the frozen one (%s vs %s): %s\n' \
                       "$have_rt" "$want_rt" "$rt_used"
            fi
        fi
    fi
fi

# Linker path is folded to <CLANG> in diagnostics.
linker_path="$linker"
if [ -z "$linker_path" ]; then
    linker_path="${VYN_LINKER:-}"
fi
if [ -z "$linker_path" ]; then
    linker_path=$(command -v clang++ 2>/dev/null || true)
fi

rt_paths=()
clang_paths=()
if [ -n "$rt_used" ]; then
    rt_paths+=("$rt_used")
    rt_paths+=("${rt_used//\\//}")
fi
if [ -n "$linker_path" ]; then
    clang_paths+=("$linker_path")
    clang_paths+=("${linker_path//\\//}")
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

if [ -z "$temp_root" ]; then
    temp_root="${TMPDIR:-/tmp}"
fi
mkdir -p "$temp_root" || fail "cannot create temp root: $temp_root"
temp_base=$(cd "$temp_root" && pwd -P)
stamp=$(date +%Y%m%d_%H%M%S_%3N 2>/dev/null || date +%Y%m%d_%H%M%S)
work=$(mktemp -d "$temp_base/h93check_${stamp}_$$_XXXXXX") || fail "cannot create run directory under $temp_base"
work=$(cd "$work" && pwd -P)
checks_dir="$work/checks"
mkdir -p "$checks_dir" || fail "cannot create checks directory"

# --- embedded binary-record helper --------------------------------------------
helper_py="$work/_golden_helper.py"
cat > "$helper_py" <<'PY'
import argparse
import hashlib
import os
import re
import sys

ROOT_BS = re.compile(r'(?<=[A-Za-z0-9_.>])\\(?=[A-Za-z0-9_.-]+\.(?:vym|obj|o|exe)\b)')


def read_records(path):
    recs = {}
    if not path or not os.path.isfile(path):
        return recs
    with open(path, 'rb') as f:
        b = f.read()
    i = 0
    n = len(b)
    while i < n:
        j = b.find(b'\n', i)
        if j < 0:
            raise ValueError('truncated record header in ' + path)
        hdr = b[i:j].decode('utf-8')
        parts = hdr.split(' ')
        if len(parts) != 4 or parts[0] != '@@':
            raise ValueError('bad record header in %s: %s' % (path, hdr))
        key = parts[1]
        size = int(parts[2])
        ex = int(parts[3])
        start = j + 1
        if start + size > n:
            raise ValueError('truncated record body in %s: %s' % (path, key))
        recs[key] = (ex, b[start:start + size])
        i = start + size
    return recs


def read_bytes(path):
    if not path or not os.path.isfile(path):
        return b''
    with open(path, 'rb') as f:
        return f.read()


def describe_diff(expected, actual):
    n = min(len(expected), len(actual))
    off = n
    for i in range(n):
        if expected[i] != actual[i]:
            off = i
            break
    es = expected.decode('latin-1')
    as_ = actual.decode('latin-1')
    prefix = es[:off]
    line = 1
    for ch in prefix:
        if ch == '\n':
            line += 1
    elines = es.split('\n')
    alines = as_.split('\n')
    el = elines[line - 1] if (line - 1) < len(elines) else '<EOF>'
    al = alines[line - 1] if (line - 1) < len(alines) else '<EOF>'
    msg = 'byte %d (line %d; expected %d B, actual %d B)' % (
        off, line, len(expected), len(actual))
    return msg, el, al


class State:
    def __init__(self, args):
        self.section = args.section
        self.trim = args.section.lstrip('-')
        self.max_report = args.max_report
        self.reported = 0
        self.total = 0
        self.failed = 0
        self.golden_dir = args.golden_dir
        self.cache = {}
        self.exceptions = set()
        if args.exceptions and os.path.isfile(args.exceptions):
            with open(args.exceptions, 'r', encoding='utf-8', errors='replace') as f:
                for line in f:
                    t = line.strip()
                    if not t or t.startswith('#'):
                        continue
                    parts = t.split('|')
                    if len(parts) >= 2:
                        self.exceptions.add(parts[0] + '|' + parts[1])
        self.rt_paths = list(args.rt_path or [])
        self.clang_paths = list(args.clang_path or [])

    def records(self, rel):
        if rel not in self.cache:
            self.cache[rel] = read_records(os.path.join(self.golden_dir, rel))
        return self.cache[rel]

    def report(self, rel, detail, extra='', extra2=''):
        self.failed += 1
        if self.reported < self.max_report:
            print('  FAIL [%s] %s: %s' % (self.section, rel, detail))
            if extra != '':
                print('       exp: ' + extra)
            if extra2 != '':
                print('       act: ' + extra2)
            self.reported += 1
        elif self.reported == self.max_report:
            print('  ... further [%s] failures not shown' % self.section)
            self.reported += 1

    def normalize(self, data, root):
        if not data:
            return b''
        s = data.decode('latin-1')
        if root:
            s = s.replace(root, '<OUT>')
            s = s.replace(root.replace('\\', '/'), '<OUT>')
        for p in self.rt_paths:
            s = s.replace(p, '<RT>')
        for p in self.clang_paths:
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

    def check_record(self, grel, key, label, exit_code, actual_path, root):
        self.total += 1
        rec = self.records(grel).get(key)
        if rec is None:
            self.report(label, 'no golden record')
            return
        gexit, gbytes = rec
        exkey = self.trim + '|' + label
        if exkey in self.exceptions:
            if gexit >= 0:
                self.report(label, 'exception recorded but golden exit is ' + str(gexit))
                return
            if exit_code < 0:
                self.report(label, 'port crashed (' + str(exit_code) +
                            ') on an oracle-crash fixture')
            return
        if gexit != exit_code:
            self.report(label, 'exit expected %d, actual %d' % (gexit, exit_code))
            return
        actual = read_bytes(actual_path)
        if root:
            actual = self.normalize(actual, root)
        if actual != gbytes:
            msg, el, al = describe_diff(gbytes, actual)
            self.report(label, 'output differs at ' + msg, el, al)

    def check_hash(self, rel, what, expected_sha, expected_size, actual_path):
        self.total += 1
        exists = bool(actual_path) and os.path.isfile(actual_path)
        if expected_sha == '-':
            if exists:
                self.report(rel, what + ' should not exist, but was written')
            return
        if not exists:
            self.report(rel, what + ' missing')
            return
        h = hashlib.sha256()
        size = 0
        with open(actual_path, 'rb') as f:
            while True:
                chunk = f.read(1 << 20)
                if not chunk:
                    break
                h.update(chunk)
                size += len(chunk)
        sha = h.hexdigest().upper()
        if sha != expected_sha or size != int(expected_size):
            self.report(rel, what + ' differs',
                        '%s (%d B)' % (expected_sha, int(expected_size)),
                        '%s (%d B)' % (sha, size))

    def check_side(self, rel, exec_dir):
        recs = self.records('link/sideeffects.txt')
        expected = []
        for key, (_ex, data) in recs.items():
            bar = key.find('|')
            if bar > 0 and key[:bar] == rel:
                expected.append((key[bar + 1:], data))
        actual = {}
        if exec_dir and os.path.isdir(exec_dir):
            for root, dirs, files in os.walk(exec_dir):
                dirs.sort()
                files.sort()
                for fn in files:
                    full = os.path.join(root, fn)
                    name = os.path.relpath(full, exec_dir).replace(os.sep, '/')
                    actual[name] = full
        expected_names = set()
        for name, data in expected:
            expected_names.add(name)
            self.total += 1
            if name not in actual:
                self.report(rel, 'side-effect file missing: ' + name)
            else:
                with open(actual[name], 'rb') as f:
                    got = f.read()
                if got != data:
                    self.report(rel, 'side-effect file differs: ' + name)
        for name in actual:
            if name not in expected_names:
                self.total += 1
                self.report(rel, 'unexpected side-effect file: ' + name)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--golden-dir', default='')
    ap.add_argument('--section', default='')
    ap.add_argument('--max-report', type=int, default=10)
    ap.add_argument('--exceptions', default='')
    ap.add_argument('--rt-path', action='append', default=[])
    ap.add_argument('--clang-path', action='append', default=[])
    ap.add_argument('--stats-file', default='')
    ap.add_argument('--list-exits', default='')
    args = ap.parse_args()

    if args.list_exits:
        recs = read_records(args.list_exits)
        out = sys.stdout.buffer
        for key, (ex, _data) in recs.items():
            out.write(('%s\t%d\n' % (key, ex)).encode('utf-8', 'surrogateescape'))
        return 0

    st = State(args)
    for raw in sys.stdin.buffer:
        line = raw.decode('utf-8', 'surrogateescape').rstrip('\n')
        if line.endswith('\r'):
            line = line[:-1]
        if not line:
            continue
        f = line.split('\t')
        kind = f[0]
        if kind == 'R':
            f = (f + [''] * 7)[:7]
            st.check_record(f[1], f[2], f[3], int(f[4]), f[5], f[6])
        elif kind == 'H':
            f = (f + [''] * 6)[:6]
            st.check_hash(f[1], f[2], f[3], f[4], f[5])
        elif kind == 'F':
            f = (f + [''] * 3)[:3]
            st.report(f[1], f[2])
        elif kind == 'S':
            f = (f + [''] * 3)[:3]
            st.check_side(f[1], f[2])
        else:
            raise ValueError('unknown check line: ' + kind)
    if args.stats_file:
        with open(args.stats_file, 'w', encoding='ascii') as out:
            out.write('%d\n%d\n' % (st.total, st.failed))
    return 0


if __name__ == '__main__':
    sys.exit(main())
PY

# --- verification helper ------------------------------------------------------
helper_common=(--golden-dir "$golden_dir" --max-report "$max_report"
               --exceptions "$golden_dir/exceptions.txt")
for p in "${rt_paths[@]}"; do
    helper_common+=(--rt-path "$p")
done
for p in "${clang_paths[@]}"; do
    helper_common+=(--clang-path "$p")
done

TOTAL=0
FAILED=0

append_r() {
    printf 'R\t%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5" "$6" >> "$checks_file"
}

append_h() {
    printf 'H\t%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$4" "$5" >> "$checks_file"
}

append_f() {
    printf 'F\t%s\t%s\n' "$1" "$2" >> "$checks_file"
}

append_s() {
    printf 'S\t%s\t%s\n' "$1" "$2" >> "$checks_file"
}

run_checks() { # checks_file display stats_file
    local checks_file="$1" display="$2" stats="$3" hcode st_total st_failed
    python3 "$helper_py" "${helper_common[@]}" --section="$display" --stats-file="$stats" \
        < "$checks_file"
    hcode=$?
    if [ "$hcode" -ne 0 ]; then
        fail "golden helper failed (exit $hcode) in section $display"
    fi
    { read -r st_total; read -r st_failed; } < "$stats"
    TOTAL=$((TOTAL + st_total))
    FAILED=$((FAILED + st_failed))
}

read_file_or() {
    local file="$1" def="${2:-0}" v
    if [ -f "$file" ]; then
        v=$(<"$file")
        printf '%s' "${v//$'\r'/}"
    else
        printf '%s' "$def"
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
        if [ $((RUN_DONE % 250)) -eq 0 ]; then
            printf '       %s / %s\n' "$RUN_DONE" "$RUN_TOTAL"
        fi
    fi
}

finish_jobs() {
    wait 2>/dev/null || true
    RUN_ACTIVE=0
}

# --- driver invocations -------------------------------------------------------
build_args() {
    ARGS=()
    local mode="$1" rel="$2" out1="$3" out2="$4" dir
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
    return 0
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
    build_args "$mode" "$rel" "" ""
    run_merged_capture "$cap" "$tmp" "$driver_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_c() { # rel dir
    local rel="$1" dir="$2"
    local tmp="$dir/tmp" cap="$dir/capture.txt" obj="$dir/out.o" vym="$dir/out.vym" code
    mkdir -p "$dir" "$tmp" || return 1
    rm -f "$obj" "$vym"
    build_args c "$rel" "$obj" ""
    run_merged_capture "$cap" "$tmp" "$driver_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_o() { # rel dir
    local rel="$1" dir="$2"
    local tmp="$dir/tmp" cap="$dir/capture.txt" pre="$dir/out.i" code
    mkdir -p "$dir" "$tmp" || return 1
    rm -f "$pre"
    build_args o "$rel" "$pre" ""
    run_merged_capture "$cap" "$tmp" "$driver_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_run() { # rel dir
    local rel="$1" dir="$2"
    local tmp="$dir/tmp" rwd="$dir/run" out="$dir/i.out" err="$dir/i.err" code
    mkdir -p "$dir" "$tmp" "$rwd" || return 1
    build_args run "$rel" "" ""
    run_separate_capture "$rwd" "$tmp" "$out" "$err" "$driver_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_link() { # rel dir run_exe
    local rel="$1" dir="$2" run_exe="$3"
    local tmp="$dir/tmp" cap="$dir/capture.txt" exe="$dir/app"
    local exec_cwd="$dir/exec" out="$dir/l.out" err="$dir/l.err"
    local code rc
    mkdir -p "$dir" "$tmp" || return 1
    rm -f "$exe"
    build_args link "$rel" "$exe" ""
    run_merged_capture "$cap" "$tmp" "$driver_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
    if [ "$run_exe" = "1" ] && [ "$code" -eq 0 ] && [ -f "$exe" ]; then
        mkdir -p "$exec_cwd"
        run_separate_capture "$exec_cwd" "$tmp" "$out" "$err" "$exe"
        rc=$?
        printf 'ran=1\nexec_exit=%s\n' "$rc" > "$dir/exec_status"
    else
        printf 'ran=0\n' > "$dir/exec_status"
    fi
}

load_tsv() { # path -> sets obj_sha/obj_size/vym_sha/vym_size
    local path="$1" name c1 c2 c3 c4 rest
    if [ ! -f "$path" ]; then
        return 0
    fi
    while IFS=$'\t' read -r name c1 c2 c3 c4 rest || [ -n "$name" ]; do
        name="${name%$'\r'}"
        [ -n "$name" ] || continue
        obj_sha["$name"]="$c1"
        obj_size["$name"]="$c2"
        vym_sha["$name"]="$c3"
        vym_size["$name"]="$c4"
    done < "$path"
}

# --- 1. dump modes ------------------------------------------------------------
for mode in lex tokens ast hir mir llvm; do
    if [ -z "${mode_set[$mode]:-}" ]; then continue; fi
    file="$golden_dir/dump/$mode.txt"
    if [ ! -f "$file" ]; then
        fail "golden section missing: dump/$mode.txt"
    fi
    display="--$mode"
    printf '[%s] %s fixtures ...\n' "$mode" "${#fixtures[@]}"
    RUN_TOTAL=${#fixtures[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${fixtures[@]}"; do
        spawn_job worker_dump "$rel" "$work/${mode}_j$idx" "$mode"
        idx=$((idx + 1))
    done
    finish_jobs
    checks_file="$checks_dir/dump_$mode.tsv"
    : > "$checks_file"
    idx=0
    for rel in "${fixtures[@]}"; do
        dir="$work/${mode}_j$idx"
        exit_code=$(read_file_or "$dir/exit" 125)
        append_r "dump/$mode.txt" "$rel" "$rel" "$exit_code" "$dir/capture.txt" "$dir"
        idx=$((idx + 1))
    done
    run_checks "$checks_file" "$display" "$checks_dir/dump_$mode.stats"
done

# --- 2. -c: merged output + object/.vym hash ----------------------------------
if [ -n "${mode_set[c]:-}" ]; then
    file="$golden_dir/compile/c.txt"
    tsv_path="$golden_dir/compile/objects.tsv"
    if [ ! -f "$file" ]; then
        fail "golden section missing: compile/c.txt"
    fi
    display="-c"
    printf '[c] %s fixtures ...\n' "${#fixtures[@]}"
    RUN_TOTAL=${#fixtures[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${fixtures[@]}"; do
        spawn_job worker_c "$rel" "$work/c_j$idx"
        idx=$((idx + 1))
    done
    finish_jobs
    declare -A obj_sha=() obj_size=() vym_sha=() vym_size=()
    load_tsv "$tsv_path"
    checks_file="$checks_dir/c.tsv"
    : > "$checks_file"
    idx=0
    for rel in "${fixtures[@]}"; do
        dir="$work/c_j$idx"
        exit_code=$(read_file_or "$dir/exit" 125)
        append_r "compile/c.txt" "$rel" "$rel" "$exit_code" "$dir/capture.txt" "$dir"
        if [ -z "${obj_sha[$rel]:-}" ]; then
            append_f "$rel" "no golden object row"
        else
            append_h "$rel" "object" "${obj_sha[$rel]}" "${obj_size[$rel]}" "$dir/out.o"
            append_h "$rel" "module interface" "${vym_sha[$rel]}" "${vym_size[$rel]}" "$dir/out.vym"
        fi
        idx=$((idx + 1))
    done
    run_checks "$checks_file" "$display" "$checks_dir/c.stats"
fi

# --- 3. -o *.i: merged output + preprocessed file hash ------------------------
if [ -n "${mode_set[o]:-}" ]; then
    file="$golden_dir/compile/o.txt"
    tsv_path="$golden_dir/compile/preproc.tsv"
    if [ ! -f "$file" ]; then
        fail "golden section missing: compile/o.txt"
    fi
    display="-o"
    printf '[o] %s fixtures ...\n' "${#fixtures[@]}"
    RUN_TOTAL=${#fixtures[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${fixtures[@]}"; do
        spawn_job worker_o "$rel" "$work/o_j$idx"
        idx=$((idx + 1))
    done
    finish_jobs
    declare -A obj_sha=() obj_size=() vym_sha=() vym_size=()
    load_tsv "$tsv_path"
    checks_file="$checks_dir/o.tsv"
    : > "$checks_file"
    idx=0
    for rel in "${fixtures[@]}"; do
        dir="$work/o_j$idx"
        exit_code=$(read_file_or "$dir/exit" 125)
        append_r "compile/o.txt" "$rel" "$rel" "$exit_code" "$dir/capture.txt" "$dir"
        if [ -z "${obj_sha[$rel]:-}" ]; then
            append_f "$rel" "no golden preprocessed row"
        else
            append_h "$rel" "preprocessed file" "${obj_sha[$rel]}" "${obj_size[$rel]}" "$dir/out.i"
        fi
        idx=$((idx + 1))
    done
    run_checks "$checks_file" "$display" "$checks_dir/o.stats"
fi

# --- 4. --run -----------------------------------------------------------------
if [ -n "${mode_set[run]:-}" ]; then
    file_out="$golden_dir/interp/stdout.txt"
    if [ ! -f "$file_out" ]; then
        fail "golden section missing: interp/stdout.txt"
    fi
    display="--run"
    interp=()
    for rel in "${fixtures[@]}"; do
        if [[ "$rel" == selfhost/corpus/interp/* ]]; then
            interp+=("$rel")
        fi
    done
    printf '[run] %s fixtures ...\n' "${#interp[@]}"
    RUN_TOTAL=${#interp[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${interp[@]}"; do
        spawn_job worker_run "$rel" "$work/run_j$idx"
        idx=$((idx + 1))
    done
    finish_jobs
    checks_file="$checks_dir/run.tsv"
    : > "$checks_file"
    idx=0
    for rel in "${interp[@]}"; do
        dir="$work/run_j$idx"
        exit_code=$(read_file_or "$dir/exit" 125)
        append_r "interp/stdout.txt" "$rel" "$rel (stdout)" "$exit_code" "$dir/i.out" ""
        append_r "interp/stderr.txt" "$rel" "$rel (stderr)" "$exit_code" "$dir/i.err" ""
        idx=$((idx + 1))
    done
    run_checks "$checks_file" "$display" "$checks_dir/run.stats"
fi

# --- 5. link + run ------------------------------------------------------------
if [ -n "${mode_set[link]:-}" ]; then
    file_diag="$golden_dir/link/diag.txt"
    if [ ! -f "$file_diag" ]; then
        fail "golden section missing: link/diag.txt"
    fi
    display="link"
    link_fixtures=()
    for rel in "${fixtures[@]}"; do
        if [[ "$rel" == selfhost/corpus/codegen/* ]]; then
            link_fixtures+=("$rel")
        fi
    done
    printf '[link] %s fixtures ...\n' "${#link_fixtures[@]}"
    declare -A nondet=() diag_exit=()
    nondet_path="$golden_dir/link/nondet.txt"
    if [ -f "$nondet_path" ]; then
        while IFS= read -r l || [ -n "$l" ]; do
            l="${l%$'\r'}"
            if [ -n "$l" ]; then nondet["$l"]=1; fi
        done < "$nondet_path"
    fi
    python3 "$helper_py" --list-exits "$file_diag" > "$work/diag_exits.tsv" \
        || fail "cannot read golden records: link/diag.txt"
    while IFS=$'\t' read -r k ex || [ -n "$k" ]; do
        k="${k%$'\r'}"
        if [ -n "$k" ]; then diag_exit["$k"]="$ex"; fi
    done < "$work/diag_exits.tsv"

    RUN_TOTAL=${#link_fixtures[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${link_fixtures[@]}"; do
        run_flag=0
        if [ "${diag_exit[$rel]:-}" = "0" ] && [ -z "${nondet[$rel]:-}" ]; then
            run_flag=1
        fi
        spawn_job worker_link "$rel" "$work/link_j$idx" "$run_flag"
        idx=$((idx + 1))
    done
    finish_jobs
    checks_file="$checks_dir/link.tsv"
    : > "$checks_file"
    idx=0
    for rel in "${link_fixtures[@]}"; do
        dir="$work/link_j$idx"
        exit_code=$(read_file_or "$dir/exit" 125)
        append_r "link/diag.txt" "$rel" "$rel (link)" "$exit_code" "$dir/capture.txt" "$dir"
        gexit="${diag_exit[$rel]:-}"
        if [ -n "$gexit" ] && [ "$gexit" = "0" ] && [ "$exit_code" = "0" ] &&
           [ -z "${nondet[$rel]:-}" ]; then
            if [ ! -f "$dir/app" ]; then
                append_f "$rel" "link succeeded but wrote no executable"
            else
                exec_exit=$(awk -F= '$1=="exec_exit" { print $2; exit }' \
                            "$dir/exec_status" 2>/dev/null || true)
                if [ -z "$exec_exit" ]; then exec_exit=0; fi
                append_r "link/stdout.txt" "$rel" "$rel (stdout)" "$exec_exit" "$dir/l.out" ""
                append_r "link/stderr.txt" "$rel" "$rel (stderr)" "$exec_exit" "$dir/l.err" ""
                append_s "$rel" "$dir/exec"
            fi
        fi
        idx=$((idx + 1))
    done
    run_checks "$checks_file" "$display" "$checks_dir/link.stats"
fi

# --- summary ------------------------------------------------------------------
printf 'checks: %s, failures: %s\n' "$TOTAL" "$FAILED"
if [ "$FAILED" -ne 0 ]; then
    printf '%s\n' '--- GOLDEN CHECK FAIL ---'
    exit 1
fi
printf '%s\n' "--- GOLDEN CHECK PASS (${#fixtures[@]} fixtures) ---"
exit 0
