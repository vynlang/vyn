#!/usr/bin/env bash
# selfhost/check_linker.sh - W2: direct ld.lld smoke check.
#
# Checks that the self-hosted driver compiles and runs user programs when
# `VYN_LINKER` points at `ld.lld` (the direct ELF link path added in
# W2/0.7.7), without asking a compiler driver (clang++) to link.
#
# Fixtures:
#   164_printf_basic.vyn  normal program  -> prints "n = 42", exit 0
#   244_import_c.vyn      import c        -> exit 42 (headers need clang++/g++)
#   243_import_cpp.vyn    import cpp      -> exit 42 (headers need clang++/g++)
#
# The header fixtures are skipped when no C/C++ compiler (clang++/clang/g++/gcc)
# is on PATH; the normal fixture still runs.
#
# When no ld.lld is available the script prints SKIP and exits 0: W2 asks for
# this check when lld is installed on the machine.
#
# Usage (from the repository root, after selfhost/build.sh built a stage 1):
#   selfhost/check_linker.sh --driver <run>/stage1/vyn_selfhost \
#       --runtime <run>/rt.o --temp-root /tmp/w2link
#
# Nothing is written into the repository working tree.

set -u

usage() {
    cat <<'EOF'
Usage: selfhost/check_linker.sh --driver FILE [options]

  --driver FILE          built vyn_selfhost compiler (required)
  --runtime FILE         runtime object the driver links with (default:
                         $VYNRT_LIB_PATH)
  --vym-dir DIR          prebuilt .vym interfaces appended as -I
  --linker FILE          lld executable (default: $VYN_LINKER when ld.lld*,
                         PATH, then /usr/bin/ld.lld*, /usr/lib/llvm-*/bin/ld.lld)
  --temp-root DIR        scratch directory (default: $TMPDIR or /tmp)
  -h, --help             show this help
EOF
}

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

driver=""
runtime=""
vym_dir=""
linker=""
temp_root=""

while [ $# -gt 0 ]; do
    case "$1" in
        --driver) [ $# -ge 2 ] || fail "--driver needs a value"; driver="$2"; shift 2 ;;
        --driver=*) driver="${1#*=}"; shift ;;
        --runtime) [ $# -ge 2 ] || fail "--runtime needs a value"; runtime="$2"; shift 2 ;;
        --runtime=*) runtime="${1#*=}"; shift ;;
        --vym-dir) [ $# -ge 2 ] || fail "--vym-dir needs a value"; vym_dir="$2"; shift 2 ;;
        --vym-dir=*) vym_dir="${1#*=}"; shift ;;
        --linker) [ $# -ge 2 ] || fail "--linker needs a value"; linker="$2"; shift 2 ;;
        --linker=*) linker="${1#*=}"; shift ;;
        --temp-root) [ $# -ge 2 ] || fail "--temp-root needs a value"; temp_root="$2"; shift 2 ;;
        --temp-root=*) temp_root="${1#*=}"; shift ;;
        -h|--help) usage; exit 0 ;;
        *) fail "unknown option: $1" ;;
    esac
done

[ -n "$driver" ] || fail "--driver is required"
[ -f "$driver" ] || fail "driver not found: $driver"
driver_path=$(cd "$(dirname "$driver")" && pwd -P)/$(basename "$driver")

rt_used="$runtime"
if [ -z "$rt_used" ]; then rt_used="${VYNRT_LIB_PATH:-}"; fi
[ -n "$rt_used" ] || fail "runtime object not found (pass --runtime or set VYNRT_LIB_PATH)"
[ -f "$rt_used" ] || fail "runtime object not found: $rt_used"
rt_used=$(cd "$(dirname "$rt_used")" && pwd -P)/$(basename "$rt_used")
export VYNRT_LIB_PATH="$rt_used"

if [ -n "$vym_dir" ]; then
    [ -d "$vym_dir" ] || fail "vym dir not found: $vym_dir"
    vym_dir=$(cd "$vym_dir" && pwd -P)
fi

# Locate ld.lld the way the driver does: --linker, VYN_LINKER (when it names
# ld.lld or ld.lld-*), PATH, /usr/bin/ld.lld*, /usr/lib/llvm-*/bin/ld.lld.
lld="$linker"
if [ -z "$lld" ] && [ -n "${VYN_LINKER:-}" ]; then
    base=$(basename "$VYN_LINKER")
    case "$base" in
        ld.lld|ld.lld-*) lld="$VYN_LINKER" ;;
    esac
fi
if [ -z "$lld" ]; then
    lld=$(command -v ld.lld 2>/dev/null || true)
fi
if [ -z "$lld" ]; then
    for cand in /usr/bin/ld.lld /usr/bin/ld.lld-* /usr/lib/llvm-*/bin/ld.lld; do
        if [ -x "$cand" ]; then lld="$cand"; break; fi
    done
fi
if [ -z "$lld" ] || [ ! -x "$lld" ]; then
    echo "SKIP: no ld.lld found (set --linker, VYN_LINKER or PATH)"
    exit 0
fi
lld=$(cd "$(dirname "$lld")" && pwd -P)/$(basename "$lld")
export VYN_LINKER="$lld"

header_compiler=""
for name in clang++ clang g++ gcc; do
    if command -v "$name" >/dev/null 2>&1; then
        header_compiler=$(command -v "$name")
        break
    fi
done

temp_base="$temp_root"
if [ -z "$temp_base" ]; then temp_base="${TMPDIR:-/tmp}"; fi
mkdir -p "$temp_base" || fail "cannot create temp root: $temp_base"
run_dir="$temp_base/w2link_$(date +%Y%m%d_%H%M%S)_$$"
mkdir -p "$run_dir" || fail "cannot create run dir: $run_dir"

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
repo=$(cd "$script_dir/.." && pwd -P)
corpus="$repo/selfhost/corpus/codegen"
[ -d "$corpus" ] || fail "corpus not found: $corpus"

echo "linker: $lld"
if [ -n "$header_compiler" ]; then
    echo "header compiler: $header_compiler"
else
    echo "header compiler: none (import c/cpp fixtures will be skipped)"
fi

pass=0
fail_count=0
skipped=0

# run_case <file> <needs-header 0|1> <expected-exit> <expected-stdout>
run_case() {
    local file="$1" needs_header="$2" want_exit="$3" want_out="$4"
    local src="$corpus/$file"
    if [ ! -f "$src" ]; then
        echo "SKIP $file (not in corpus)"
        skipped=$((skipped + 1))
        return
    fi
    if [ "$needs_header" = "1" ] && [ -z "$header_compiler" ]; then
        echo "SKIP $file (no clang++/clang/g++/gcc to compile headers)"
        skipped=$((skipped + 1))
        return
    fi
    local exe="$run_dir/${file%.vyn}"
    rm -f "$exe"
    local args=()
    [ -n "$vym_dir" ] && args+=("-I" "$vym_dir")
    args+=("$src" "-o" "$exe")
    local compile_out compile_rc
    compile_out=$("$driver_path" "${args[@]}" 2>&1)
    compile_rc=$?
    if [ "$compile_rc" -ne 0 ] || [ ! -x "$exe" ]; then
        echo "FAIL $file (compile exit $compile_rc)"
        printf '%s\n' "$compile_out"
        fail_count=$((fail_count + 1))
        return
    fi
    local run_out run_rc norm
    run_out=$("$exe" 2>&1)
    run_rc=$?
    norm=$(printf '%s' "$run_out" | sed -e 's/\r$//')
    if [ "$run_rc" -eq "$want_exit" ] && [ "$norm" = "$want_out" ]; then
        echo "PASS $file (exit $run_rc)"
        pass=$((pass + 1))
    else
        echo "FAIL $file (run exit $run_rc, expected $want_exit; stdout [$norm], expected [$want_out])"
        fail_count=$((fail_count + 1))
    fi
}

run_case "164_printf_basic.vyn" 0 0 "n = 42"
run_case "244_import_c.vyn" 1 42 ""
run_case "243_import_cpp.vyn" 1 42 ""

echo "W2 linker check: PASS $pass / $((pass + fail_count)) (skipped $skipped)"
if [ "$fail_count" -ne 0 ]; then exit 1; fi
echo "PASS: VYN_LINKER=ld.lld direct link works"
exit 0
