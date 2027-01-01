#!/usr/bin/env bash
# selfhost/update_golden.sh - Linux port of `selfhost/update_golden.ps1`.
#
# Re-baselines part of `selfhost/golden/linux/` with a self-hosted compiler.
# Records use the same length-prefixed format and path/text normalisation as
# `freeze_golden.sh` / `check_golden.sh`.  Only the records of the selected
# fixtures are rewritten; every other byte in the golden tree is left alone.
# Provenance is tracked in `manifest.txt` as
# `provenance=<fixture>|expected:<reason>`.
#
# The default `--golden selfhost/golden` resolves to the host lane
# (`selfhost/golden/linux/`), and the manifest's `platform=linux` is required;
# the Windows baseline is never touched from a Linux host.
#
# Usage (from the repository root):
#   selfhost/update_golden.sh --driver <stage1>/vyn_selfhost \
#       --reason O6b.1 --fixture 'h10_C1_*' --vym-dir <std-vym>
#   ... --fixture 245_move_pointer.vyn --modes llvm,link
#   ... --fixture '*' --modes c
#   ... --dry-run
#   ... --parallel 1
#
# `--filter` is accepted as an alias for `--fixture`.  Fixtures run through a
# pool of at most 5 workers (the 8 GB limit); each has its own output and
# TEMP/TMP directory.  Linux only.

set -o pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd "$script_dir/.." && pwd)

fail() {
    printf 'FAILED: %s\n' "$*"
    exit 1
}

usage() {
    cat <<'EOF'
Usage: selfhost/update_golden.sh --driver FILE --reason TAG --fixture GLOB [options]

  --driver FILE          compiler driver to run (required)
  --reason TAG           provenance tag: H10.<n>, I<n>[a-z], A<n>[a-z], O<n>[.<n>][a-z], P<n>[a-z], W<n>[a-z] or B<n>[a-z], optionally + -fix
  --fixture GLOB         fixture file-name wildcard (required; alias --filter)
  --golden DIR           golden root or tree (default: selfhost/golden)
  --temp-root DIR        scratch parent directory (default: $TMPDIR or /tmp)
  --runtime FILE         runtime object the driver links with (default:
                         $VYNRT_LIB_PATH, then build/rt.o)
  --linker FILE          linker whose path is folded to <CLANG> (default:
                         $VYN_LINKER, then clang++ on PATH)
  --vym-dir DIR          prebuilt .vym interfaces appended to each fixture's -I
  --timeout-sec N        per-process timeout, default 120
  --modes LIST           default: lex,tokens,ast,hir,mir,llvm,c,o,run,link
  --max-report N         added/changed keys listed per file, default 20
  --parallel N           fixtures run concurrently, 1..5 (default: 5)
  --corpus-only          select only fixtures already listed in corpus.txt
  --dry-run              print the diff report, write nothing
  -h, --help             show this help

Linux only.  Use selfhost/update_golden.ps1 on Windows.
EOF
}

driver=""
reason=""
fixture=""
golden="selfhost/golden"
temp_root=""
runtime=""
linker=""
vym_dir=""
timeout_sec=120
modes="lex,tokens,ast,hir,mir,llvm,c,o,run,link"
max_report=20
parallel=5
dry_run=0
corpus_only=0

while [ $# -gt 0 ]; do
    case "$1" in
        --driver) [ $# -ge 2 ] || fail "--driver needs a value"; driver="$2"; shift 2 ;;
        --driver=*) driver="${1#*=}"; shift ;;
        --reason) [ $# -ge 2 ] || fail "--reason needs a value"; reason="$2"; shift 2 ;;
        --reason=*) reason="${1#*=}"; shift ;;
        --fixture|--filter) [ $# -ge 2 ] || fail "$1 needs a value"; fixture="$2"; shift 2 ;;
        --fixture=*|--filter=*) fixture="${1#*=}"; shift ;;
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
        --max-report) [ $# -ge 2 ] || fail "--max-report needs a value"; max_report="$2"; shift 2 ;;
        --max-report=*) max_report="${1#*=}"; shift ;;
        --parallel) [ $# -ge 2 ] || fail "--parallel needs a value"; parallel="$2"; shift 2 ;;
        --parallel=*) parallel="${1#*=}"; shift ;;
        --corpus-only) corpus_only=1; shift ;;
        --dry-run) dry_run=1; shift ;;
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
if [ -z "$driver" ]; then fail "--driver is required"; fi
if [ -z "$reason" ]; then fail "--reason is required"; fi
if [ -z "$fixture" ]; then fail "--fixture is required"; fi
if [[ ! "$reason" =~ ^(H10\.[0-9]+|I[0-9]+[a-z]?|A[0-9]+[a-z]?|O[0-9]+(\.[0-9]+)?[a-z]?|P[0-9]+[a-z]?|W[0-9]+[a-z]?|B[0-9]+[a-z]?)(-fix)?$ ]]; then
    fail "--reason must look like H10.4, I1, A1 or A4b, O1 or O5.5, P1, W1 or B0, optionally with -fix suffix (got '$reason'); provenance is a post-oracle roadmap step"
fi

if [ "$(uname -s 2>/dev/null)" != "Linux" ]; then
    fail "selfhost/update_golden.sh supports Linux only (use selfhost/update_golden.ps1 on Windows)"
fi
host_platform="linux"

command -v python3 >/dev/null 2>&1 || fail "python3 is required to decode length-prefixed golden records"

cd "$repo" || fail "cannot enter repository: $repo"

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
golden_dir="$golden_root"
if [ ! -f "$golden_dir/manifest.txt" ]; then
    golden_dir="$golden_root/$host_platform"
fi
manifest_path="$golden_dir/manifest.txt"
corpus_path="$golden_dir/corpus.txt"
[ -f "$manifest_path" ] || fail "missing from the golden tree: $manifest_path"
[ -f "$corpus_path" ] || fail "missing from the golden tree: $corpus_path"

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

declare -A mode_set=()
IFS=',' read -r -a mode_list <<< "$modes"
for m in "${mode_list[@]}"; do
    m=$(printf '%s' "$m" | tr -d '[:space:]')
    if [ -n "$m" ]; then
        mode_set["$m"]=1
    fi
done
all_modes=(lex tokens ast hir mir llvm c o run link)
full_modes=1
for m in "${all_modes[@]}"; do
    if [ -z "${mode_set[$m]:-}" ]; then
        full_modes=0
    fi
done

# --- corpus selection ---------------------------------------------------------
corpus=()
while IFS= read -r rel || [ -n "$rel" ]; do
    rel="${rel%$'\r'}"
    [ -n "$rel" ] || continue
    corpus+=("$rel")
done < "$corpus_path"
declare -A corpus_set=()
for rel in "${corpus[@]}"; do
    corpus_set["$rel"]=1
done

mapfile -t on_disk < <(find selfhost/corpus -type f -name '*.vyn' -printf 'selfhost/corpus/%P\n' | LC_ALL=C sort)
declare -A on_disk_set=()
for rel in "${on_disk[@]}"; do
    on_disk_set["$rel"]=1
done

candidates=()
while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    candidates+=("$rel")
done < <(
    {
        for rel in "${corpus[@]}"; do printf '%s\n' "$rel"; done
        if [ "$corpus_only" -eq 0 ]; then
            for rel in "${on_disk[@]}"; do
                if [ -z "${corpus_set[$rel]:-}" ]; then printf '%s\n' "$rel"; fi
            done
        fi
    } | LC_ALL=C sort -u
)
selected=()
shopt -s nocasematch
for rel in "${candidates[@]}"; do
    leaf="${rel##*/}"
    if [[ "$leaf" == $fixture ]]; then
        selected+=("$rel")
    fi
done
shopt -u nocasematch
if [ "${#selected[@]}" -eq 0 ]; then
    fail "no fixtures matched --fixture '$fixture'"
fi

new_fixtures=()
for rel in "${selected[@]}"; do
    if [ -z "${on_disk_set[$rel]:-}" ]; then
        fail "selected fixture is missing from the corpus: $rel"
    fi
    if [ -z "${corpus_set[$rel]:-}" ]; then
        new_fixtures+=("$rel")
    fi
done
if [ "${#new_fixtures[@]}" -gt 0 ] && [ "$full_modes" -eq 0 ]; then
    fail "new fixture(s) need a full-mode update so every golden section has a record; drop --modes or use the default"
fi
printf 'update: %s fixture(s), reason %s\n' "${#selected[@]}" "$reason"
printf 'golden: %s\n' "$golden_dir"
if [ "${#new_fixtures[@]}" -gt 0 ]; then
    new_joined=$(IFS=,; printf '%s' "${new_fixtures[*]}" | sed 's/,/, /g')
    printf 'new fixtures: %s\n' "$new_joined"
fi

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

# --- scratch -------------------------------------------------------------------
if [ -z "$temp_root" ]; then
    temp_root="${TMPDIR:-/tmp}"
fi
mkdir -p "$temp_root" || fail "cannot create temp root: $temp_root"
temp_base=$(cd "$temp_root" && pwd -P)
stamp=$(date +%Y%m%d_%H%M%S_%3N 2>/dev/null || date +%Y%m%d_%H%M%S)
work=$(mktemp -d "$temp_base/h100golden_${stamp}_$$_XXXXXX") || fail "cannot create run directory under $temp_base"
work=$(cd "$work" && pwd -P)
printf 'run directory: %s\n' "$work"

# --- driver invocations --------------------------------------------------------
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
    run_merged_capture "$cap" "$tmp" "$driver_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_c() { # rel dir
    local rel="$1" dir="$2"
    local tmp="$dir/tmp" cap="$dir/capture.txt" obj="$dir/out.o" vym="$dir/out.vym" code
    mkdir -p "$dir" "$tmp" || return 1
    rm -f "$obj" "$vym"
    build_args c "$rel" "$obj"
    run_merged_capture "$cap" "$tmp" "$driver_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_o() { # rel dir
    local rel="$1" dir="$2"
    local tmp="$dir/tmp" cap="$dir/capture.txt" pre="$dir/out.i" code
    mkdir -p "$dir" "$tmp" || return 1
    rm -f "$pre"
    build_args o "$rel" "$pre"
    run_merged_capture "$cap" "$tmp" "$driver_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_run() { # rel dir
    local rel="$1" dir="$2"
    local tmp="$dir/tmp" rwd="$dir/run" out="$dir/i.out" err="$dir/i.err" code
    mkdir -p "$dir" "$tmp" "$rwd" || return 1
    build_args run "$rel" ""
    run_separate_capture "$rwd" "$tmp" "$out" "$err" "$driver_path" "${ARGS[@]}"
    code=$?
    printf '%s\n' "$code" > "$dir/exit"
}

worker_link() { # rel dir
    local rel="$1" dir="$2"
    local tmp="$dir/tmp" cap="$dir/capture.txt" exe="$dir/app" code rc
    mkdir -p "$dir" "$tmp" || return 1
    rm -f "$exe"
    build_args link "$rel" "$exe"
    run_merged_capture "$cap" "$tmp" "$driver_path" "${ARGS[@]}"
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

write_jobs_file() { # jobs_file mode_prefix rel_array? handled inline
    :
}

# --- selected / new fixture lists ---------------------------------------------
{
    for rel in "${selected[@]}"; do printf '%s\n' "$rel"; done
} > "$work/selected.txt"
{
    for rel in "${new_fixtures[@]}"; do printf '%s\n' "$rel"; done
} > "$work/newfixtures.txt"

interp_fixtures=()
link_fixtures=()
for rel in "${selected[@]}"; do
    case "$rel" in
        selfhost/corpus/interp/*) interp_fixtures+=("$rel") ;;
    esac
    case "$rel" in
        selfhost/corpus/codegen/*) link_fixtures+=("$rel") ;;
    esac
done

# --- 1. dump modes ------------------------------------------------------------
for mode in lex tokens ast hir mir llvm; do
    if [ -z "${mode_set[$mode]:-}" ]; then continue; fi
    printf '[dump] --%s over %s fixtures ...\n' "$mode" "${#selected[@]}"
    RUN_TOTAL=${#selected[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${selected[@]}"; do
        spawn_job worker_dump "$rel" "$work/dump_${mode}_j$idx" "$mode"
        idx=$((idx + 1))
    done
    finish_jobs
    jobs_file="$work/dump_${mode}.jobs"
    : > "$jobs_file"
    idx=0
    for rel in "${selected[@]}"; do
        dir="$work/dump_${mode}_j$idx"
        exit_code=$(read_exit_or_fail "$dir/exit" "$rel") || exit 1
        printf '%s\t%s\t%s\n' "$rel" "$dir" "$exit_code" >> "$jobs_file"
        idx=$((idx + 1))
    done
done

# --- 2. -c --------------------------------------------------------------------
if [ -n "${mode_set[c]:-}" ]; then
    printf '[c] -c over %s fixtures ...\n' "${#selected[@]}"
    RUN_TOTAL=${#selected[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${selected[@]}"; do
        spawn_job worker_c "$rel" "$work/c_j$idx"
        idx=$((idx + 1))
    done
    finish_jobs
    jobs_file="$work/c.jobs"
    : > "$jobs_file"
    idx=0
    for rel in "${selected[@]}"; do
        dir="$work/c_j$idx"
        exit_code=$(read_exit_or_fail "$dir/exit" "$rel") || exit 1
        printf '%s\t%s\t%s\n' "$rel" "$dir" "$exit_code" >> "$jobs_file"
        idx=$((idx + 1))
    done
fi

# --- 3. -o --------------------------------------------------------------------
if [ -n "${mode_set[o]:-}" ]; then
    printf '[o] -o *.i over %s fixtures ...\n' "${#selected[@]}"
    RUN_TOTAL=${#selected[@]}; RUN_DONE=0; RUN_ACTIVE=0
    idx=0
    for rel in "${selected[@]}"; do
        spawn_job worker_o "$rel" "$work/o_j$idx"
        idx=$((idx + 1))
    done
    finish_jobs
    jobs_file="$work/o.jobs"
    : > "$jobs_file"
    idx=0
    for rel in "${selected[@]}"; do
        dir="$work/o_j$idx"
        exit_code=$(read_exit_or_fail "$dir/exit" "$rel") || exit 1
        printf '%s\t%s\t%s\n' "$rel" "$dir" "$exit_code" >> "$jobs_file"
        idx=$((idx + 1))
    done
fi

# --- 4. --run -----------------------------------------------------------------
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
fi

# --- 5. link + run ------------------------------------------------------------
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
fi

# --- merge / report helper ----------------------------------------------------
helper_py="$work/_update_helper.py"
cat > "$helper_py" <<'PY'
import argparse
import datetime
import hashlib
import os
import re
import sys

ROOT_BS = re.compile(r'(?<=[A-Za-z0-9_.>])\\(?=[A-Za-z0-9_.-]+\.(?:vym|obj|o|exe)\b)')


def read_bytes(path):
    if not path or not os.path.isfile(path):
        return b''
    with open(path, 'rb') as f:
        return f.read()


def read_text(path):
    if not path or not os.path.isfile(path):
        return None
    with open(path, 'rb') as f:
        return f.read().decode('utf-8')


def sha_file(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        while True:
            chunk = f.read(1 << 20)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest().upper()


def file_info(path):
    if not os.path.isfile(path):
        return '-', 0
    return sha_file(path), os.path.getsize(path)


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
    s = s.replace('\n', '\n')
    if s.endswith('\n'):
        s = s[:-1]
    return (s + '\n').encode('latin-1')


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


class State:
    def __init__(self, golden_dir, rt_paths, clang_paths, max_report):
        self.golden_dir = golden_dir
        self.rt_paths = rt_paths
        self.clang_paths = clang_paths
        self.max_report = max_report
        self.record_updates = {}
        self.record_removals = {}
        self.tsv_updates = {}
        self.dump_updated = set()
        self.changed_fixtures = set()

    def gpath(self, rel):
        return os.path.join(self.golden_dir, rel)

    def set_record(self, file, key, exit_code, data):
        hdr = ('@@ %s %d %d\n' % (key, len(data), exit_code)).encode('utf-8')
        self.record_updates.setdefault(file, {})[key] = hdr + data

    def set_tsv(self, file, fixture, line):
        self.tsv_updates.setdefault(file, {})[fixture] = line

    def add_fixture_removals(self, file, fixture):
        path = self.gpath(file)
        if not os.path.isfile(path):
            return
        b = read_bytes(path)
        spans = self.record_spans(b, file)
        rem = self.record_removals.setdefault(file, set())
        for key, _ex, _start, _end in spans:
            if key == fixture or key.startswith(fixture + '|'):
                rem.add(key)
                self.changed_fixtures.add(fixture)

    def record_spans(self, b, what):
        spans = []
        i = 0
        n = len(b)
        while i < n:
            j = b.find(b'\n', i)
            if j < 0:
                raise ValueError('truncated record header in ' + what)
            hdr = b[i:j].decode('utf-8')
            parts = hdr.split(' ')
            if len(parts) != 4 or parts[0] != '@@':
                raise ValueError('bad record header in %s: %s' % (what, hdr))
            size = int(parts[2])
            ex = int(parts[3])
            start = j + 1
            if start + size > n:
                raise ValueError('truncated record body in %s: %s' % (what, parts[1]))
            spans.append((parts[1], ex, i, start + size))
            i = start + size
        return spans

    def merge_record_file(self, file):
        path = self.gpath(file)
        b = read_bytes(path)
        spans = self.record_spans(b, path or file)
        updates = self.record_updates.get(file, {})
        removals = self.record_removals.get(file, set())
        out = bytearray()
        used = set()
        added = changed = unchanged = removed = 0
        list_added = []
        list_changed = []
        for key, _ex, start, end in spans:
            if key in updates:
                new = updates[key]
                if b[start:end] == new:
                    unchanged += 1
                else:
                    changed += 1
                    list_changed.append(key)
                    fixture = key[:key.find('|')] if key.find('|') > 0 else key
                    self.changed_fixtures.add(fixture)
                out.extend(new)
                used.add(key)
            elif key in removals:
                removed += 1
                fixture = key[:key.find('|')] if key.find('|') > 0 else key
                self.changed_fixtures.add(fixture)
            else:
                out.extend(b[start:end])
        for key in sorted(updates.keys()):
            if key in used:
                continue
            out.extend(updates[key])
            added += 1
            list_added.append(key)
            fixture = key[:key.find('|')] if key.find('|') > 0 else key
            self.changed_fixtures.add(fixture)
        if added == 0 and changed == 0 and removed == 0:
            return None
        return {
            'file': file, 'bytes': bytes(out), 'text': None,
            'added': added, 'changed': changed, 'removed': removed,
            'unchanged': unchanged, 'added_keys': list_added,
            'changed_keys': list_changed,
        }

    def merge_tsv_file(self, file):
        path = self.gpath(file)
        lines = []
        if os.path.isfile(path):
            raw = read_text(path) or ''
            for line in raw.split('\n'):
                if line.endswith('\r'):
                    line = line[:-1]
                if line != '':
                    lines.append(line)
        updates = self.tsv_updates.get(file, {})
        out = []
        used = set()
        added = changed = unchanged = 0
        list_added = []
        list_changed = []
        for line in lines:
            tab = line.find('\t')
            key = line[:tab] if tab >= 0 else line
            if key in updates:
                new = updates[key]
                if new == line:
                    unchanged += 1
                else:
                    changed += 1
                    list_changed.append(key)
                    self.changed_fixtures.add(key)
                out.append(new)
                used.add(key)
            else:
                out.append(line)
        for key in sorted(updates.keys()):
            if key in used:
                continue
            out.append(updates[key])
            added += 1
            list_added.append(key)
            self.changed_fixtures.add(key)
        if added == 0 and changed == 0:
            return None
        text = '\n'.join(out)
        if text != '':
            text += '\n'
        return {
            'file': file, 'bytes': None, 'text': text,
            'added': added, 'changed': changed, 'removed': 0,
            'unchanged': unchanged, 'added_keys': list_added,
            'changed_keys': list_changed,
        }


def crash(exit_code):
    return exit_code < 0 or exit_code >= 124


def read_status(path, rel, what):
    text = read_text(path)
    if text is None:
        raise RuntimeError('missing %s for %s' % (what, rel))
    try:
        return int(text.strip())
    except ValueError:
        raise RuntimeError('bad %s for %s: %s' % (what, rel, text.strip()))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--golden-dir', required=True)
    ap.add_argument('--work', required=True)
    ap.add_argument('--reason', required=True)
    ap.add_argument('--modes', required=True)
    ap.add_argument('--max-report', type=int, required=True)
    ap.add_argument('--new-file', required=True)
    ap.add_argument('--dry-run', action='store_true')
    ap.add_argument('--rt-path', action='append', default=[])
    ap.add_argument('--clang-path', action='append', default=[])
    args = ap.parse_args()

    st = State(args.golden_dir, args.rt_path, args.clang_path, args.max_report)
    work = args.work
    mode_set = set()
    for m in args.modes.split(','):
        m = m.strip()
        if m:
            mode_set.add(m)

    new_fixtures = []
    if os.path.isfile(args.new_file):
        with open(args.new_file, 'r', encoding='utf-8') as f:
            for line in f:
                line = line.rstrip('\n')
                if line.endswith('\r'):
                    line = line[:-1]
                if line:
                    new_fixtures.append(line)

    # --- 1. dump modes --------------------------------------------------------
    for mode in ('lex', 'tokens', 'ast', 'hir', 'mir', 'llvm'):
        if mode not in mode_set:
            continue
        for rel, d, ex in read_jobs(os.path.join(work, 'dump_%s.jobs' % mode)):
            if crash(ex):
                print('FAILED: driver crashed (%d) on %s --%s' % (ex, rel, mode))
                return 1
            text = normalize(read_bytes(os.path.join(d, 'capture.txt')), d,
                             args.rt_path, args.clang_path)
            st.set_record('dump/%s.txt' % mode, rel, ex, text)
            st.dump_updated.add(mode + '|' + rel)

    # --- 2. -c -----------------------------------------------------------------
    if 'c' in mode_set:
        for rel, d, ex in read_jobs(os.path.join(work, 'c.jobs')):
            if crash(ex):
                print('FAILED: driver crashed (%d) on %s -c' % (ex, rel))
                return 1
            text = normalize(read_bytes(os.path.join(d, 'capture.txt')), d,
                             args.rt_path, args.clang_path)
            st.set_record('compile/c.txt', rel, ex, text)
            osha, osize = file_info(os.path.join(d, 'out.o'))
            vsha, vsize = file_info(os.path.join(d, 'out.vym'))
            st.set_tsv('compile/objects.tsv', rel,
                       '%s\t%s\t%d\t%s\t%d' % (rel, osha, osize, vsha, vsize))

    # --- 3. -o -----------------------------------------------------------------
    if 'o' in mode_set:
        for rel, d, ex in read_jobs(os.path.join(work, 'o.jobs')):
            if crash(ex):
                print('FAILED: driver crashed (%d) on %s -o' % (ex, rel))
                return 1
            text = normalize(read_bytes(os.path.join(d, 'capture.txt')), d,
                             args.rt_path, args.clang_path)
            st.set_record('compile/o.txt', rel, ex, text)
            psha, psize = file_info(os.path.join(d, 'out.i'))
            st.set_tsv('compile/preproc.tsv', rel,
                       '%s\t%s\t%d' % (rel, psha, psize))

    # --- 4. --run --------------------------------------------------------------
    if 'run' in mode_set:
        for rel, d, ex in read_jobs(os.path.join(work, 'run.jobs')):
            if crash(ex):
                print('FAILED: driver crashed (%d) on %s --run' % (ex, rel))
                return 1
            st.set_record('interp/stdout.txt', rel, ex,
                          read_bytes(os.path.join(d, 'i.out')))
            st.set_record('interp/stderr.txt', rel, ex,
                          read_bytes(os.path.join(d, 'i.err')))

    # --- link state ------------------------------------------------------------
    nondet_path = st.gpath('link/nondet.txt')
    nondet = set()
    if os.path.isfile(nondet_path):
        raw = read_text(nondet_path) or ''
        for line in raw.split('\n'):
            if line.endswith('\r'):
                line = line[:-1]
            if line != '':
                nondet.add(line)

    if 'link' in mode_set:
        for rel, d, ex in read_jobs(os.path.join(work, 'link.jobs')):
            if crash(ex):
                print('FAILED: driver crashed (%d) on %s link' % (ex, rel))
                return 1
            text = normalize(read_bytes(os.path.join(d, 'capture.txt')), d,
                             args.rt_path, args.clang_path)
            st.set_record('link/diag.txt', rel, ex, text)
            if ex == 0:
                if not os.path.isfile(os.path.join(d, 'app')):
                    print('FAILED: link succeeded without an executable: ' + rel)
                    return 1
                e1 = read_status(os.path.join(d, 'exec1.exit'), rel, 'run status')
                e2 = read_status(os.path.join(d, 'exec2.exit'), rel, 'run status')
                out1 = read_bytes(os.path.join(d, 'l1.out'))
                out2 = read_bytes(os.path.join(d, 'l2.out'))
                err1 = read_bytes(os.path.join(d, 'l1.err'))
                err2 = read_bytes(os.path.join(d, 'l2.err'))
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
                    if rel not in nondet:
                        st.changed_fixtures.add(rel)
                    nondet.add(rel)
                    st.add_fixture_removals('link/stdout.txt', rel)
                    st.add_fixture_removals('link/stderr.txt', rel)
                    st.add_fixture_removals('link/sideeffects.txt', rel)
                else:
                    if rel in nondet:
                        nondet.discard(rel)
                        st.changed_fixtures.add(rel)
                    st.set_record('link/stdout.txt', rel, e1, out1)
                    st.set_record('link/stderr.txt', rel, e1, err1)
                    st.add_fixture_removals('link/sideeffects.txt', rel)
                    for name, full in files1:
                        st.set_record('link/sideeffects.txt', rel + '|' + name, 0,
                                      read_bytes(full))
            else:
                st.add_fixture_removals('link/stdout.txt', rel)
                st.add_fixture_removals('link/stderr.txt', rel)
                st.add_fixture_removals('link/sideeffects.txt', rel)
                if rel in nondet:
                    nondet.discard(rel)
                    st.changed_fixtures.add(rel)

    # --- exceptions ------------------------------------------------------------
    exceptions_path = st.gpath('exceptions.txt')
    exceptions = {}
    if os.path.isfile(exceptions_path):
        raw = read_text(exceptions_path) or ''
        for line in raw.split('\n'):
            if line.endswith('\r'):
                line = line[:-1]
            t = line.strip()
            if t == '' or t.startswith('#'):
                continue
            f = t.split('|')
            if len(f) >= 2:
                exceptions[f[0] + '|' + f[1]] = t

    for key in sorted(st.dump_updated):
        if key in exceptions:
            fixture = key[key.find('|') + 1:]
            del exceptions[key]
            st.changed_fixtures.add(fixture)

    exc_text = '# mode|fixture|reason - oracle crash records (no reference output).\n'
    exc_keys = sorted(exceptions.keys())
    if exc_keys:
        exc_text += '\n'.join(exceptions[k] for k in exc_keys) + '\n'
    old_exc = read_text(exceptions_path)
    if old_exc is None:
        old_exc = ''
    exc_changed = exc_text != old_exc

    # --- merge touched sections ------------------------------------------------
    touched = []
    for f in st.record_updates:
        if f not in touched:
            touched.append(f)
    for f in st.record_removals:
        if f not in touched:
            touched.append(f)
    results = []
    for file in sorted(touched):
        r = st.merge_record_file(file)
        if r is not None:
            results.append(r)
    for file in sorted(st.tsv_updates.keys()):
        r = st.merge_tsv_file(file)
        if r is not None:
            results.append(r)

    # --- corpus ----------------------------------------------------------------
    corpus_path = st.gpath('corpus.txt')
    old_corpus = []
    if os.path.isfile(corpus_path):
        raw = read_text(corpus_path) or ''
        for line in raw.split('\n'):
            if line.endswith('\r'):
                line = line[:-1]
            if line != '':
                old_corpus.append(line)
    new_corpus = list(old_corpus) + list(new_fixtures)
    corpus_changed = len(new_fixtures) > 0

    nondet_keys = sorted(nondet)
    nondet_text = ''
    if nondet_keys:
        nondet_text = '\n'.join(nondet_keys) + '\n'
    old_nondet_text = read_text(nondet_path)
    if old_nondet_text is None:
        old_nondet_text = ''
    nondet_changed = ('link' in mode_set) and (nondet_text != old_nondet_text)

    # --- manifest --------------------------------------------------------------
    manifest_path = st.gpath('manifest.txt')
    manifest_raw = read_text(manifest_path)
    if manifest_raw is None:
        print('FAILED: missing manifest: ' + manifest_path)
        return 1
    manifest_lines = []
    for line in manifest_raw.split('\n'):
        if line.endswith('\r'):
            line = line[:-1]
        manifest_lines.append(line)
    if manifest_lines and manifest_lines[-1] == '':
        manifest_lines.pop()
    manifest_text = '\n'.join(manifest_lines) + '\n'
    changed_fixtures = sorted(st.changed_fixtures)
    manifest_changed = False

    def set_manifest_line(key, value):
        for i in range(len(manifest_lines)):
            if manifest_lines[i].startswith(key + '='):
                manifest_lines[i] = key + '=' + value
                return
        manifest_lines.append(key + '=' + value)

    if (results or corpus_changed or nondet_changed or exc_changed
            or changed_fixtures):
        set_manifest_line('fixtures', str(len(new_corpus)))
        set_manifest_line('interp_fixtures', str(sum(
            1 for r in new_corpus if r.startswith('selfhost/corpus/interp/'))))
        set_manifest_line('link_fixtures', str(sum(
            1 for r in new_corpus if r.startswith('selfhost/corpus/codegen/'))))
        set_manifest_line('nondet', str(len(nondet_keys)))
        set_manifest_line('updated',
                          datetime.datetime.now(datetime.timezone.utc)
                          .strftime('%Y-%m-%dT%H:%M:%SZ'))
        set_manifest_line('updated_reason', args.reason)
        keep = []
        for line in manifest_lines:
            if line.startswith('provenance='):
                v = line[len('provenance='):]
                bar = v.find('|')
                fx = v[:bar] if bar > 0 else v
                if fx in changed_fixtures:
                    continue
            keep.append(line)
        for fx in changed_fixtures:
            keep.append('provenance=' + fx + '|expected:' + args.reason)
        manifest_lines = keep
        new_manifest_text = '\n'.join(manifest_lines) + '\n'
        manifest_changed = new_manifest_text != manifest_text

    # --- report ----------------------------------------------------------------
    total_added = total_changed = total_removed = 0
    for r in results:
        total_added += r['added']
        total_changed += r['changed']
        total_removed += r['removed']
        print('[%s] +%d ~%d -%d (unchanged %d)' % (
            r['file'], r['added'], r['changed'], r['removed'], r['unchanged']))
        for k in r['added_keys'][:args.max_report]:
            print('  + ' + k)
        for k in r['changed_keys'][:args.max_report]:
            print('  ~ ' + k)
        extra = len(r['added_keys']) + len(r['changed_keys'])
        if extra > args.max_report:
            print('  ... %d more' % (extra - args.max_report))
    print('records: +%d ~%d -%d' % (total_added, total_changed, total_removed))
    if corpus_changed:
        print('corpus.txt: +%d fixture(s)' % len(new_fixtures))
    if nondet_changed:
        print('link/nondet.txt: %d fixture(s)' % len(nondet_keys))
    if exc_changed:
        print('exceptions.txt: %d record(s)' % len(exceptions))
    if manifest_changed:
        print('manifest.txt: provenance -> expected:' + args.reason)

    nothing = (not results and not corpus_changed and not nondet_changed
               and not exc_changed)
    if nothing:
        print('no golden changes')
        return 0
    if args.dry_run:
        print('--- DRY RUN: nothing written ---')
        return 0

    # --- write only changed files ---------------------------------------------
    def write_bytes_file(path, data):
        parent = os.path.dirname(path)
        if parent:
            os.makedirs(parent, exist_ok=True)
        with open(path, 'wb') as f:
            f.write(data)

    for r in results:
        path = st.gpath(r['file'])
        if r['text'] is not None:
            write_bytes_file(path, r['text'].encode('utf-8'))
        else:
            write_bytes_file(path, r['bytes'])
    if corpus_changed:
        write_bytes_file(corpus_path,
                         ('\n'.join(new_corpus) + '\n').encode('utf-8'))
    if nondet_changed:
        write_bytes_file(nondet_path, nondet_text.encode('utf-8'))
    if exc_changed:
        write_bytes_file(exceptions_path, exc_text.encode('utf-8'))
    if manifest_changed:
        write_bytes_file(manifest_path,
                         ('\n'.join(manifest_lines) + '\n').encode('utf-8'))

    print('GOLDEN UPDATED (%d fixture(s), %s)'
          % (len(changed_fixtures), args.reason))
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except Exception as exc:
        print('FAILED: ' + str(exc))
        sys.exit(1)

PY

helper_common=(--golden-dir "$golden_dir" --work "$work" --reason "$reason"
               --modes "$modes" --max-report "$max_report"
               --new-file "$work/newfixtures.txt")
if [ "$dry_run" -eq 1 ]; then
    helper_common+=(--dry-run)
fi
for p in "${rt_paths[@]}"; do
    helper_common+=(--rt-path "$p")
done
for p in "${clang_paths[@]}"; do
    helper_common+=(--clang-path "$p")
done

python3 "$helper_py" "${helper_common[@]}" || exit 1
rm -rf "$work"
exit 0
