#!/usr/bin/env bash
# selfhost/build.sh - H9.5/O5.5: bootstrap and F2 on Linux (Bash port of build.ps1).
#
# Same chain as `selfhost/build.ps1`, using the Linux seed instead of the
# Windows PE seed:
#
#   stage 0 (seed)  ->  stage 1  (F2: stage 1 and stage 2 agree)
#                   ->  stage 2
#
# F2 holds when every stage 2 object and `.vym` is byte-identical to stage 1's,
# the runtime object stage 1 builds from `std/rt.vyn` is byte-identical to the
# one stage 0 built, and the stage 2 executable is byte-identical to stage 1's.
# The two stages are linked by this harness (clang++ + the LLVM libraries +
# `rt.o`); `--self-link` additionally has stage 1 link stage 2 by itself.
# Since W1 (0.7.6) the harness links the static LLVM archives by default
# (`llvm-config --link-static --libs x86 passes`), with gc-sections and strip
# at link time, so the release compiler does not depend on libLLVM.so;
# `--llvm-shared` selects shared LLVM (rpath) for distro packaging.
#
# `--golden` builds the std module interfaces the corpus imports and runs
# `selfhost/check_golden.sh` against `selfhost/golden/linux/`.
#
# Linux differences from build.ps1:
#   * no `.exe` suffix on the stage executables; objects are `.o`, runtime `rt.o`;
#   * no `-Wl,/Brepro` (PE-only); ELF links are deterministic without it;
#   * LLVM is located from --llvm-root, $LLVM_ROOT, the clang++ symlink target,
#     `llvm-config` / `llvm-config-<version>` on PATH, or /usr/lib/llvm-*;
#   * static LLVM by default (`--link-static`); `--llvm-shared` keeps the
#     old shared + rpath link for distro packages (exports VYN_LLVM_SHARED=1);
#   * the seed is expected at `selfhost/bootstrap/linux/vyn-stage0` with its
#     pinned `vyn-stage0.sha256`; the Windows seed is untouched.
#
# Nothing is written into the repository: every object, `.vym`, executable and
# scratch file lives in a per-run directory under --temp-root (or $TMPDIR).
#
# Usage (from the repository root, with LLVM installed):
#   selfhost/build.sh --golden
#   selfhost/build.sh --temp-root /tmp/h95 --self-link --golden
#   selfhost/build.sh --stage0 /path/to/vyn-stage0
#
# Exit 0 iff the bootstrap chain (and the optional gates) pass.

set -u
set -o pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo=$(cd "$script_dir/.." && pwd)

fail() {
    printf 'FAILED: %s\n' "$*"
    exit 1
}

usage() {
    cat <<'EOF'
Usage: selfhost/build.sh [options]

  --temp-root DIR       per-run scratch directory (default: $TMPDIR or /tmp)
  --llvm-root DIR       LLVM installation root
  --llvm-shared         link shared LLVM (distro packaging, rpath); default is static
  --stage0 FILE         Linux stage 0 seed (default: selfhost/bootstrap/linux/vyn-stage0)
  --stage1-file FILE    write the path of the built stage 1 compiler here
  --version VERSION     version stamp baked into buildinfo (default: 0.7.6)
  --git-hash HASH       git hash for buildinfo (default: git HEAD, else unknown)
  --self-link           also have stage 1 link stage 2 (--self-link)
  --golden              also run selfhost/check_golden.sh
  --skip-hash-check     accept the default seed without checking its SHA-256
  -h, --help            show this help

Linux only.  Use selfhost/build.ps1 on Windows.
EOF
}

temp_root=""
llvm_root_arg=""
llvm_shared=0
stage0_arg=""
stage1_file=""
version="0.7.6"
git_hash=""
self_link=0
golden=0
skip_hash_check=0

while [ $# -gt 0 ]; do
    case "$1" in
        --temp-root) temp_root="${2-}"; shift 2 ;;
        --llvm-root) llvm_root_arg="${2-}"; shift 2 ;;
        --llvm-shared) llvm_shared=1; shift ;;
        --stage0) stage0_arg="${2-}"; shift 2 ;;
        --stage1-file) stage1_file="${2-}"; shift 2 ;;
        --version) version="${2-}"; shift 2 ;;
        --git-hash) git_hash="${2-}"; shift 2 ;;
        --self-link) self_link=1; shift ;;
        --golden) golden=1; shift ;;
        --skip-hash-check) skip_hash_check=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) fail "unknown option: $1 (try --help)" ;;
    esac
done

if [ "$(uname -s 2>/dev/null)" != "Linux" ]; then
    fail "selfhost/build.sh supports Linux only (use selfhost/build.ps1 on Windows)"
fi

# --- stage 0: the pinned Vyn-built Linux seed ---------------------------------
default_seed="$script_dir/bootstrap/linux/vyn-stage0"
seed_file="$default_seed"
if [ -n "$stage0_arg" ]; then
    seed_file="$stage0_arg"
fi
if [ ! -f "$seed_file" ]; then
    fail "Linux stage 0 seed not found: $seed_file (expected at selfhost/bootstrap/linux/vyn-stage0, or pass --stage0; the checked-in vyn-stage0.exe is the Windows seed)"
fi
seed_file=$(cd "$(dirname "$seed_file")" && pwd)/$(basename "$seed_file")
if [ "$skip_hash_check" -eq 1 ]; then
    printf '      seed hash: not checked (--skip-hash-check)\n'
elif [ -n "$stage0_arg" ]; then
    printf '      seed hash: not checked (custom --stage0)\n'
else
    hash_file="$script_dir/bootstrap/linux/vyn-stage0.sha256"
    if [ ! -f "$hash_file" ]; then
        fail "Linux seed hash file not found: $hash_file (add it or pass --skip-hash-check)"
    fi
    want=$(awk 'NF { print tolower($1); exit }' "$hash_file")
    have=$(sha256sum "$seed_file" | awk '{ print tolower($1) }')
    if [ -z "$want" ] || [ "$want" != "$have" ]; then
        fail "stage 0 hash mismatch: expected $want, got $have"
    fi
    printf '      seed hash: %s\n' "$have"
fi

# --- locate LLVM --------------------------------------------------------------
llvm_cfg_in_root() {
    [ -n "$1" ] && [ -x "$1/bin/llvm-config" ]
}

find_root_from_clang() {
    local c="$1" real cand
    [ -n "$c" ] || return 1
    real=$(readlink -f "$c" 2>/dev/null || printf '%s' "$c")
    cand=$(cd "$(dirname "$real")/.." 2>/dev/null && pwd) || return 1
    if llvm_cfg_in_root "$cand"; then
        printf '%s\n' "$cand"
        return 0
    fi
    return 1
}

llvm_root=""
if llvm_cfg_in_root "$llvm_root_arg"; then
    llvm_root="$llvm_root_arg"
elif llvm_cfg_in_root "${LLVM_ROOT:-}"; then
    llvm_root="$LLVM_ROOT"
fi
if [ -z "$llvm_root" ]; then
    clang_path=$(command -v clang++ 2>/dev/null || true)
    if [ -n "$clang_path" ]; then
        cand=$(find_root_from_clang "$clang_path" || true)
        if [ -n "$cand" ]; then llvm_root="$cand"; fi
    fi
fi
if [ -z "$llvm_root" ]; then
    for name in llvm-config llvm-config-21 llvm-config-20 llvm-config-19 \
                llvm-config-18 llvm-config-17 llvm-config-16 llvm-config-15 \
                llvm-config-14; do
        cfg=$(command -v "$name" 2>/dev/null || true)
        if [ -n "$cfg" ]; then
            prefix=$("$cfg" --prefix 2>/dev/null || true)
            if llvm_cfg_in_root "$prefix"; then
                llvm_root="$prefix"
                break
            fi
        fi
    done
fi
if [ -z "$llvm_root" ]; then
    while IFS= read -r cfg; do
        [ -x "$cfg" ] || continue
        prefix=$(cd "$(dirname "$cfg")/.." 2>/dev/null && pwd)
        if llvm_cfg_in_root "$prefix"; then llvm_root="$prefix"; fi
    done < <(ls -1 /usr/lib/llvm-*/bin/llvm-config 2>/dev/null | sort -V)
fi
if [ -z "$llvm_root" ]; then
    fail "LLVM not found: pass --llvm-root, set LLVM_ROOT, or install llvm-config/clang++"
fi

llvm_config="$llvm_root/bin/llvm-config"
clang="$llvm_root/bin/clang++"
if [ ! -x "$clang" ]; then
    clang=$(command -v clang++ 2>/dev/null || true)
fi
if [ -z "$clang" ] || [ ! -x "$clang" ]; then
    fail "clang++ not found: install clang++ or set --llvm-root"
fi
export LLVM_ROOT="$llvm_root"
export VYN_LLVM_SHARED="$llvm_shared"
if [ -z "${VYN_LINKER:-}" ]; then
    export VYN_LINKER="$clang"
fi

# --- scratch ------------------------------------------------------------------
if [ -z "$temp_root" ]; then
    temp_root="${TMPDIR:-/tmp}"
fi
mkdir -p "$temp_root" || fail "cannot create --temp-root: $temp_root"
run_dir=$(mktemp -d "$temp_root/h97_bootstrap_XXXXXX") || fail "cannot create run directory under $temp_root"
stage1="$run_dir/stage1"
stage2="$run_dir/stage2"
mkdir -p "$stage1" "$stage2" || fail "cannot create stage directories"
printf 'run directory: %s\n' "$run_dir"

# --- version stamp (H9.7) -----------------------------------------------------
if [ -z "$git_hash" ]; then
    git_hash="unknown"
    if h=$(git -C "$repo" rev-parse --short=12 HEAD 2>/dev/null); then
        [ -n "$h" ] && git_hash="$h"
    fi
fi
if ! [[ "$git_hash" =~ ^[0-9a-fA-F]{7,40}$ ]]; then
    git_hash="unknown"
fi
if ! [[ "$version" =~ ^[0-9A-Za-z.+-]+$ ]]; then
    fail "bad --version: $version"
fi
buildinfo_src="$run_dir/buildinfo.vyn"
cat > "$buildinfo_src" <<EOF
#pragma vyn cnumber
export module buildinfo;

export struct BuildInfo {
    const char* version() { return "$version"; }
    const char* git_hash() { return "$git_hash"; }
};
EOF
printf '      version: %s (%s)\n' "$version" "$git_hash"

# Every compiler process inherits this isolated temp directory.
export TMPDIR="$run_dir"
export TEMP="$run_dir"
export TMP="$run_dir"

run_sep() {
    local out="$1" err="$2"
    shift 2
    ( cd "$repo" && "$@" ) >"$out" 2>"$err"
}

bytes_equal() {
    [ -f "$1" ] && [ -f "$2" ] && cmp -s "$1" "$2"
}

sha_upper() {
    sha256sum "$1" | awk '{ print toupper($1) }'
}

show_err() {
    local file="$1" max="${2:-10}"
    [ -f "$file" ] && sed -n "1,${max}p" "$file"
}

# --- the compiler's own sources ------------------------------------------------
vynrt="$run_dir/rt.o"
rt_out="$run_dir/build_rt.out"
rt_err="$run_dir/build_rt.err"
run_sep "$rt_out" "$rt_err" "$seed_file" -c "$repo/std/rt.vyn" -I "$repo/std" -o "$vynrt"
rt_code=$?
if [ "$rt_code" -ne 0 ] || [ ! -f "$vynrt" ]; then
    fail "runtime build failed (exit $rt_code); see $rt_err"
fi
export VYNRT_LIB_PATH="$vynrt"

module_dirs=(selfhost/common selfhost/parsing selfhost/hir selfhost/mir \
             selfhost/codegen selfhost/app std)
mod_names=(buildinfo io alloc arena diagnostic token lexer preprocessor ast parser \
           module_io cli imports hir hir_builder mir mir_builder interpreter \
           emitter codegen pipeline)
mod_roots=("$run_dir" std std std selfhost/common selfhost/parsing selfhost/parsing \
           selfhost/parsing selfhost/parsing selfhost/parsing selfhost/parsing \
           selfhost/app selfhost/app selfhost/hir selfhost/hir selfhost/mir \
           selfhost/mir selfhost/mir selfhost/codegen selfhost/codegen selfhost/app)
main_src="$repo/selfhost/app/main.vyn"
obj_ext="o"

link_order=(diagnostic token lexer preprocessor ast parser module_io imports cli \
            hir hir_builder mir mir_builder interpreter pipeline emitter codegen \
            io buildinfo arena alloc)

# --- LLVM libraries -----------------------------------------------------------
# W1 (0.7.6): static LLVM archives are the default so the release compiler
# does not need libLLVM.so at runtime.  --llvm-shared keeps the old shared
# link (rpath) for distro packaging.
if [ "$llvm_shared" -eq 1 ]; then
    llvm_link_mode="--link-shared"
else
    llvm_link_mode="--link-static"
fi
llvm_libs_text=$("$llvm_config" "$llvm_link_mode" --libs x86 passes 2>/dev/null || true)
llvm_libs=()
if [ -n "$llvm_libs_text" ]; then
    read -r -a llvm_libs <<< "$llvm_libs_text"
fi
if [ "${#llvm_libs[@]}" -eq 0 ]; then
    if [ "$llvm_shared" -eq 1 ]; then
        fail "llvm-config --link-shared --libs x86 passes returned nothing (need shared libLLVM)"
    fi
    fail "llvm-config --link-static --libs x86 passes returned nothing (install LLVM static archives or pass --llvm-shared)"
fi
llvm_libdir=$("$llvm_config" --libdir 2>/dev/null || true)
# -Wl,--gc-sections, -Wl,--as-needed and -Wl,-s (strip) keep the static
# compiler executable small and drop unused system libraries (libz3/libxml2 on
# distro LLVM builds); the compiler's --self-link uses the same flags so
# F2/self-link stay byte-identical.
llvm_extra=("-no-pie" "-Wl,--gc-sections" "-Wl,--as-needed" "-Wl,-s")
if [ -n "$llvm_libdir" ]; then
    llvm_extra+=("-L$llvm_libdir")
    if [ "$llvm_shared" -eq 1 ]; then
        if [ "$("$llvm_config" --shared-mode 2>/dev/null || true)" = "shared" ]; then
            llvm_extra+=("-Wl,-rpath,$llvm_libdir")
        fi
    fi
fi
sys_text=$("$llvm_config" "$llvm_link_mode" --system-libs 2>/dev/null || true)
system_args=()
if [ -n "$sys_text" ]; then
    read -r -a system_args <<< "$sys_text"
fi

link_stage() {
    local outdir="$1"
    local objs=("$outdir/main.$obj_ext") name exe largs=()
    for name in "${link_order[@]}"; do
        objs+=("$outdir/$name.$obj_ext")
    done
    exe="$outdir/vyn_selfhost"
    largs=("${objs[@]}" "$vynrt" "${llvm_extra[@]}" "${llvm_libs[@]}" "${system_args[@]}" -o "$exe")
    run_sep "$outdir/link.out" "$outdir/link.err" "$clang" "${largs[@]}"
    code=$?
    if [ "$code" -ne 0 ]; then
        printf 'LINK FAILED (exit %s)\n' "$code" 
        printf 'linker: %s\n' "$clang"
        printf 'libraries: %s\n' "$(( ${#llvm_libs[@]} + ${#system_args[@]} ))"
        printf '%s\n' '--- stderr ---'
        show_err "$outdir/link.err" 40
        printf '%s\n' '--- stdout ---'
        show_err "$outdir/link.out" 40
        printf '%s\n' '--- command line ---'
        printf '%q ' "$clang" "${largs[@]}"
        printf '\n'
        exit 1
    fi
    printf '%s\n' "$exe"
}

build_stage() {
    local compiler="$1" outdir="$2"
    local inc=("-I" "$outdir") md i name rel src obj
    local out_file err_file
    for md in "${module_dirs[@]}"; do
        inc+=("-I" "$repo/$md")
    done
    for i in "${!mod_names[@]}"; do
        name="${mod_names[$i]}"
        rel="${mod_roots[$i]}"
        if [[ "$rel" = /* ]]; then
            src="$rel/$name.vyn"
        else
            src="$repo/$rel/$name.vyn"
        fi
        obj="$outdir/$name.$obj_ext"
        out_file="$outdir/b_$name.out"
        err_file="$outdir/b_$name.err"
        run_sep "$out_file" "$err_file" "$compiler" "$src" "${inc[@]}" -c -o "$obj"
        code=$?
        if [ "$code" -ne 0 ]; then
            printf 'BUILD FAILED (%s, exit %s)\n' "$name" "$code"
            show_err "$err_file" 10
            exit 1
        fi
    done
    obj="$outdir/main.$obj_ext"
    run_sep "$outdir/b_main.out" "$outdir/b_main.err" "$compiler" "$main_src" "${inc[@]}" -c -o "$obj"
    code=$?
    if [ "$code" -ne 0 ]; then
        printf 'BUILD FAILED (main, exit %s)\n' "$code"
        show_err "$outdir/b_main.err" 10
        exit 1
    fi
}

total=3
[ "$self_link" -eq 1 ] && total=$((total + 1))
[ "$golden" -eq 1 ] && total=$((total + 1))
step=0

# --- 1. stage 0 (seed) -> stage 1 ---------------------------------------------
step=$((step + 1))
printf '[%s/%s] stage 0 (seed) builds stage 1 ...\n' "$step" "$total"
printf '      seed: %s\n' "$seed_file"
build_stage "$seed_file" "$stage1"
stage1_exe=$(link_stage "$stage1")
printf '      %s\n' "$stage1_exe"

ver_want="vyn $version ($git_hash)"
run_sep "$stage1/version.out" "$stage1/version.err" "$stage1_exe" --version
ver_code=$?
ver_have=""
if [ -f "$stage1/version.out" ]; then
    ver_have=$(tr -d '\r\n' < "$stage1/version.out")
fi
if [ "$ver_code" -ne 0 ] || [ "$ver_have" != "$ver_want" ]; then
    printf "VERSION FAILED (exit %s): expected '%s', got '%s'\n" "$ver_code" "$ver_want" "$ver_have"
    show_err "$stage1/version.err" 5
    exit 1
fi
printf '      version: %s\n' "$ver_have"
if [ -n "$stage1_file" ]; then
    printf '%s\n' "$stage1_exe" > "$stage1_file" || fail "cannot write --stage1-file: $stage1_file"
fi

# --- 2. stage 1 -> stage 2 ----------------------------------------------------
step=$((step + 1))
printf '[%s/%s] stage 1 builds stage 2 ...\n' "$step" "$total"
build_stage "$stage1_exe" "$stage2"

fail_count=0
names=("${mod_names[@]}" main)
for name in "${names[@]}"; do
    a="$stage1/$name.$obj_ext"
    b="$stage2/$name.$obj_ext"
    if bytes_equal "$a" "$b"; then
        printf '      OBJ %-14s identical\n' "$name"
    else
        printf '      OBJ %-14s DIFFERENT\n' "$name"
        fail_count=$((fail_count + 1))
    fi
    ai="$stage1/$name.vym"
    bi="$stage2/$name.vym"
    if [ -f "$ai" ] && [ -f "$bi" ]; then
        if bytes_equal "$ai" "$bi"; then
            printf '      VYM %-14s identical\n' "$name"
        else
            printf '      VYM %-14s DIFFERENT\n' "$name"
            fail_count=$((fail_count + 1))
        fi
    fi
done
if [ "$fail_count" -ne 0 ]; then
    fail "stage 1 and stage 2 disagree"
fi

# --- 2b. the runtime object, rebuilt by the Vyn compiler ----------------------
rt_self="$stage2/rt.o"
run_sep "$stage2/b_rt.out" "$stage2/b_rt.err" "$stage1_exe" \
        "$repo/std/rt.vyn" -I "$repo/std" -c -o "$rt_self"
rt_self_code=$?
if [ "$rt_self_code" -ne 0 ] || [ ! -f "$rt_self" ]; then
    printf 'BUILD FAILED (rt, exit %s)\n' "$rt_self_code"
    show_err "$stage2/b_rt.err" 10
    exit 1
fi
if bytes_equal "$rt_self" "$vynrt"; then
    printf '      RT  %-14s identical\n' "rt.o"
else
    printf '      RT  %-14s DIFFERENT\n' "rt.o"
    fail "stage 1 rt.o differs from the stage 0 rt.o"
fi

# --- 3. stage 2 executable ----------------------------------------------------
step=$((step + 1))
printf '[%s/%s] linking stage 2 ...\n' "$step" "$total"
stage2_exe=$(link_stage "$stage2")
if bytes_equal "$stage1_exe" "$stage2_exe"; then
    printf '      EXE %-14s identical\n' "stage1/stage2"
else
    printf '      EXE %-14s DIFFERENT\n' "stage1/stage2"
    fail "stage 1 and stage 2 executables differ"
fi
printf '      SHA %-14s %s\n' "stage1/2" "$(sha_upper "$stage1_exe")"
printf '      SIZE %-14s %s bytes\n' "stage1/2" "$(stat -c '%s' "$stage1_exe")"

# --- 4. self-link: stage 1 links stage 2 by itself (H9.4) --------------------
if [ "$self_link" -eq 1 ]; then
    step=$((step + 1))
    printf '[%s/%s] stage 1 links stage 2 by itself ...\n' "$step" "$total"
    self_exe="$stage2/vyn_selflink"
    inc=("-I" "$stage2")
    for md in "${module_dirs[@]}"; do
        inc+=("-I" "$repo/$md")
    done
    run_sep "$stage2/selflink.out" "$stage2/selflink.err" \
            "$stage1_exe" "$main_src" "${inc[@]}" --self-link -o "$self_exe"
    code=$?
    if [ "$code" -ne 0 ]; then
        printf 'SELF-LINK FAILED (exit %s)\n' "$code"
        show_err "$stage2/selflink.err" 20
        exit 1
    fi
    if bytes_equal "$self_exe" "$stage2_exe"; then
        printf '      EXE %-14s identical\n' "self-link"
    else
        printf '      EXE %-14s DIFFERENT\n' "self-link"
        fail "self-linked executable differs from the harness link"
    fi
    printf '      SHA %-14s %s\n' "self-link" "$(sha_upper "$self_exe")"
fi

# --- 5. golden parity (oracle-free) ------------------------------------------
if [ "$golden" -eq 1 ]; then
    step=$((step + 1))
    printf '[%s/%s] golden parity of stage 1 (no oracle) ...\n' "$step" "$total"
    check="$script_dir/check_golden.sh"
    if [ ! -f "$check" ]; then fail "missing $check"; fi
    std_src="$repo/std"
    vym_dir="$run_dir/std-vym"
    mkdir -p "$vym_dir" || fail "cannot create $vym_dir"
    for name in alloc arena expected math unique_ptr vector; do
        src="$std_src/$name.vyn"
        run_sep "$vym_dir/$name.out" "$vym_dir/$name.err" \
                "$stage1_exe" "$src" -I "$vym_dir" -I "$std_src" -c -o "$vym_dir/$name.$obj_ext"
        code=$?
        if [ "$code" -ne 0 ]; then
            printf 'STD INTERFACE FAILED (std/%s.vyn, exit %s)\n' "$name" "$code"
            show_err "$vym_dir/$name.err" 10
            exit 1
        fi
        if [ ! -f "$vym_dir/$name.vym" ]; then
            fail "std/$name.vyn did not produce an .vym interface"
        fi
    done
    bash "$check" --driver "$stage1_exe" --runtime "$vynrt" \
         --vym-dir "$vym_dir" --temp-root "$run_dir/golden"
    check_code=$?
    if [ "$check_code" -ne 0 ]; then
        fail "golden check failed (exit $check_code)"
    fi
fi

printf '%s\n' '--- BOOTSTRAP PASS ---'
exit 0
