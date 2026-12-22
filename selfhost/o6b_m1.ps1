# selfhost/o6b_m1.ps1 - O6b-M1 (Persephone): linux-x64 LP64 layout + IR gate.
#
# Runs the Vyn layout fixture `selfhost/abi/o6b_linux_layout.vyn` through a
# built `vyn_selfhost.exe` with `--platform linux-x64 --llvm` (no linking),
# compiles the C++ reference `selfhost/abi/o6b_linux_ref.cpp` for
# `x86_64-unknown-linux-gnu` with clang++, and compares:
#   * the exact LLVM data layout and target triple header,
#   * every `t_*` sizeof/alignof constant folded in both IR modules,
#   * the normalized `%struct.*` definitions (explicit packed padding arrays
#     expanded to individual `i8` fields before comparing),
#   * `long` -> i64 (`t_id_long`) and `max_align_t` -> i128 (`struct Al`).
# It also checks that the default (no `--platform`) IR stays Win64/LLP64 on the
# same fixture and that `--platform linux-x64 -c` emits an ELF object.
#
# Vyn's `max_align_t` is the 16/16 `i128` spec type (vyn07.md), not glibc's
# `max_align_t`; the C++ reference spells it `__int128`.
#
# Usage (from the repository root):
#   pwsh -NoProfile -File selfhost/o6b_m1.ps1 -Driver <stage1>\vyn_selfhost.exe
#   ... -Clang D:\Cpp\Clang\bin\clang++.exe -TempRoot <dir>
#   ... -Fixture selfhost/abi/o6b_linux_layout.vyn
#   ... -Reference selfhost/abi/o6b_linux_ref.cpp

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$Clang = "clang++",
    [string]$TempRoot = "",
    [string]$Fixture = "selfhost/abi/o6b_linux_layout.vyn",
    [string]$Reference = "selfhost/abi/o6b_linux_ref.cpp",
    [int]$MaxReport = 20
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

function Fail([string]$msg) {
    Write-Output ("FAILED: " + $msg)
    exit 1
}

$repo = Split-Path $PSScriptRoot -Parent
Set-Location $repo

if (-not (Test-Path -LiteralPath $Driver -PathType Leaf)) { Fail ("driver not found: " + $Driver) }
$driverPath = (Resolve-Path -LiteralPath $Driver).Path
if (-not (Test-Path -LiteralPath $Fixture -PathType Leaf)) { Fail ("fixture not found: " + $Fixture) }
if (-not (Test-Path -LiteralPath $Reference -PathType Leaf)) { Fail ("reference source not found: " + $Reference) }

$clangCmd = Get-Command $Clang -CommandType Application -ErrorAction SilentlyContinue |
    Select-Object -First 1
if ($null -eq $clangCmd) { Fail ("clang++ not found: " + $Clang) }
$clangPath = $clangCmd.Source

$tempBase = $TempRoot
if ($tempBase -eq "") { $tempBase = [System.IO.Path]::GetTempPath() }
New-Item -ItemType Directory -Force -Path $tempBase | Out-Null
$runDir = Join-Path $tempBase ("o6b_m1_" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $runDir | Out-Null

$linuxDataLayout = 'target datalayout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"'
$linuxTriple = 'target triple = "x86_64-unknown-linux-gnu"'

function Invoke-Exe([string]$Exe, [string[]]$Argv) {
    $ErrorActionPreference = "Continue"
    $out = & $Exe @Argv 2>&1
    $rc = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    $lines = @($out | ForEach-Object { "$_" })
    return @{ Exit = $rc; Text = ($lines -join "`n") }
}

function Read-Lines([string]$Path) {
    return @([System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8) -split "`r?`n")
}

function Get-ConstantFns([string[]]$Lines) {
    # Returns @{ name = value } for every extern-C `t_*` function whose body is
    # a single `ret i64 <constant>`.
    $map = @{}
    $i = 0
    while ($i -lt $Lines.Count) {
        $m = [regex]::Match($Lines[$i], '^define\s+(?:dso_local\s+)?i64\s+@(t_[A-Za-z0-9_]+)\([^)]*\)[^{]*\{')
        if ($m.Success) {
            $name = $m.Groups[1].Value
            $j = $i + 1
            $ret = $null
            while ($j -lt $Lines.Count -and $Lines[$j] -notmatch '^\}') {
                $r = [regex]::Match($Lines[$j], '^\s*ret\s+i64\s+(-?\d+)\s*$')
                if ($r.Success) {
                    if ($null -ne $ret) { $ret = "<multiple>" }
                    else { $ret = [int64]$r.Groups[1].Value }
                }
                $j++
            }
            if ($null -ne $ret) { $map[$name] = $ret }
            $i = $j
        }
        $i++
    }
    return $map
}

function Get-Structs([string[]]$Lines) {
    # Returns @{ name = @{ packed = bool; body = normalized-body } }.
    $map = @{}
    foreach ($line in $Lines) {
        $m = [regex]::Match($line, '^%struct\.([A-Za-z0-9_]+)\s*=\s*type\s+<\{\s*(.*?)\s*\}>$')
        if ($m.Success) {
            $map[$m.Groups[1].Value] = @{ packed = $true; body = (Normalize-Body $m.Groups[2].Value) }
            continue
        }
        $m = [regex]::Match($line, '^%struct\.([A-Za-z0-9_]+)\s*=\s*type\s+\{\s*(.*?)\s*\}$')
        if ($m.Success) {
            $map[$m.Groups[1].Value] = @{ packed = $false; body = (Normalize-Body $m.Groups[2].Value) }
        }
    }
    return $map
}

function Normalize-Body([string]$Body) {
    # Expand `[N x i8]` explicit packing padding into N separate `i8` fields so
    # Vyn's spelling matches clang's field list, then normalize separators.
    $s = [regex]::Replace($Body, '\[\s*(\d+)\s*x\s*i8\s*\]', {
        param($m)
        $n = [int]$m.Groups[1].Value
        return (@('i8') * $n) -join ', '
    })
    $s = $s -replace '\s*,\s*', ', '
    $s = $s -replace '\s+', ' '
    return $s.Trim()
}

$problems = New-Object System.Collections.Generic.List[string]
function Add-Problem([string]$msg) {
    $problems.Add($msg) | Out-Null
}

try {
    # --- Vyn: Linux IR ---------------------------------------------------------
    $fixtureAbs = (Resolve-Path -LiteralPath $Fixture).Path
    $refAbs = (Resolve-Path -LiteralPath $Reference).Path
    $vynLl = Join-Path $runDir "vyn_linux.ll"
    $vyn = Invoke-Exe $driverPath @("--platform", "linux-x64", "--llvm", $fixtureAbs, "-o", $vynLl)
    if ($vyn.Exit -ne 0 -or -not (Test-Path -LiteralPath $vynLl -PathType Leaf)) {
        Write-Output ("FAILED: Vyn linux-x64 IR compile failed (exit " + $vyn.Exit + "):")
        Write-Output $vyn.Text
        exit 1
    }

    # --- clang++: Linux IR reference ------------------------------------------
    $refLl = Join-Path $runDir "ref_linux.ll"
    $ref = Invoke-Exe $clangPath @(
        "-target", "x86_64-unknown-linux-gnu",
        "-std=c++17",
        "-S", "-emit-llvm", "-O0",
        "-o", $refLl,
        $refAbs
    )
    if ($ref.Exit -ne 0 -or -not (Test-Path -LiteralPath $refLl -PathType Leaf)) {
        Write-Output ("FAILED: clang++ linux reference compile failed (exit " + $ref.Exit + "):")
        Write-Output $ref.Text
        exit 1
    }

    $vynLines = Read-Lines $vynLl
    $refLines = Read-Lines $refLl

    # --- exact header ----------------------------------------------------------
    foreach ($pair in @(@("Vyn", $vynLines), @("clang++", $refLines))) {
        $who = $pair[0]
        $lines = $pair[1]
        foreach ($need in @($linuxDataLayout, $linuxTriple)) {
            if ($lines -cnotcontains $need) { Add-Problem ($who + " IR missing exact line: " + $need) }
        }
    }

    # --- sizeof/alignof constants ---------------------------------------------
    $vynConst = Get-ConstantFns $vynLines
    $refConst = Get-ConstantFns $refLines
    foreach ($name in ($refConst.Keys | Sort-Object)) {
        if (-not $vynConst.ContainsKey($name)) {
            Add-Problem ("missing Vyn constant function t_" + $name)
        } elseif ($vynConst[$name] -ne $refConst[$name]) {
            Add-Problem ("constant " + $name + ": vyn=" + $vynConst[$name] + " clang=" + $refConst[$name])
        }
    }
    foreach ($name in ($vynConst.Keys | Sort-Object)) {
        if (-not $refConst.ContainsKey($name)) {
            Add-Problem ("extra Vyn constant function t_" + $name)
        }
    }
    if ($refConst.Count -eq 0) { Add-Problem "no t_* constant functions found in clang reference IR" }

    # Required LP64 facts (the fixture itself folds these too).
    $required = @{
        "t_prim_long_size" = 8; "t_prim_long_align" = 8;
        "t_prim_max_size" = 16; "t_prim_max_align" = 16;
        "t_s1_size" = 32; "t_s1_align" = 8;
        "t_inner_size" = 16; "t_inner_align" = 8;
        "t_outer_size" = 32; "t_outer_align" = 8;
        "t_pk1_size" = 13; "t_pk1_align" = 1;
        "t_pk2_size" = 14; "t_pk2_align" = 2;
        "t_pk4_size" = 16; "t_pk4_align" = 4;
    }
    foreach ($name in ($required.Keys | Sort-Object)) {
        if (-not $vynConst.ContainsKey($name)) {
            Add-Problem ("missing required constant " + $name)
        } elseif ($vynConst[$name] -ne $required[$name]) {
            Add-Problem ("required " + $name + "=" + $required[$name] + " got " + $vynConst[$name])
        }
    }

    # --- struct definitions ----------------------------------------------------
    $vynStructs = Get-Structs $vynLines
    $refStructs = Get-Structs $refLines
    $expectedStructs = @("S1", "S2", "S3", "Inner", "Outer", "Pk1", "Pk2", "Pk4", "PkDef", "WrapPk1", "Al")
    $alignFn = @{
        S1 = "t_s1_align"; S2 = "t_s2_align"; S3 = "t_s3_align";
        Inner = "t_inner_align"; Outer = "t_outer_align";
        Pk1 = "t_pk1_align"; Pk2 = "t_pk2_align"; Pk4 = "t_pk4_align";
        PkDef = "t_pkdef_align"; WrapPk1 = "t_wrap_align"; Al = "t_al_align";
    }
    foreach ($name in $expectedStructs) {
        if (-not $vynStructs.ContainsKey($name)) { Add-Problem ("Vyn IR missing %struct." + $name); continue }
        if (-not $refStructs.ContainsKey($name)) { Add-Problem ("clang++ IR missing %struct." + $name); continue }
        $vs = $vynStructs[$name]
        $rs = $refStructs[$name]
        if ($vs.body -ne $rs.body) {
            Add-Problem ("struct " + $name + " layout fields differ: vyn={" + $vs.body + "} clang={" + $rs.body + "}")
            continue
        }
        if ($vs.packed -ne $rs.packed) {
            # A packed marker difference is only layout-equivalent when the
            # struct's alignment is 1 (e.g. WrapPk1 around a packed Pk1).
            $af = $alignFn[$name]
            $alignVal = if ($af -and $refConst.ContainsKey($af)) { $refConst[$af] } else { -1 }
            if ($alignVal -ne 1) {
                Add-Problem ("struct " + $name + " packed marker differs (vyn=" + $vs.packed + " clang=" + $rs.packed + ")")
            }
        }
    }

    # --- explicit `long` -> i64 and `max_align_t` -> i128 ----------------------
    $vynText = $vynLines -join "`n"
    $refText = $refLines -join "`n"
    if ($vynText -notmatch '(?m)^define\s+i64\s+@t_id_long\(i64\b') {
        Add-Problem "Vyn t_id_long does not use i64 (`long` must be 64-bit on LP64)"
    }
    if ($refText -notmatch '(?m)^define\s+(?:dso_local\s+)?i64\s+@t_id_long\(i64\b') {
        Add-Problem "clang++ t_id_long signature is not i64 (unexpected reference IR)"
    }
    if (-not $vynStructs.ContainsKey("Al") -or $vynStructs["Al"].body -notmatch '\bi128\b') {
        Add-Problem "Vyn %struct.Al does not map max_align_t to i128"
    }

    # --- default (no --platform) output must stay Win64/LLP64 ------------------
    $winLl = Join-Path $runDir "vyn_win.ll"
    $win = Invoke-Exe $driverPath @("--llvm", $fixtureAbs, "-o", $winLl)
    if ($win.Exit -ne 0 -or -not (Test-Path -LiteralPath $winLl -PathType Leaf)) {
        Add-Problem ("default Win64 IR compile failed (exit " + $win.Exit + "): " + $win.Text)
    } else {
        $winLines = Read-Lines $winLl
        foreach ($line in $winLines) {
            if ($line -match '^target\s+(datalayout|triple)\s*=') {
                Add-Problem ("default IR unexpectedly contains: " + $line)
            }
        }
        $winConst = Get-ConstantFns $winLines
        if ($winConst["t_prim_long_size"] -ne 4) {
            Add-Problem ("default Win64 long size=" + $winConst["t_prim_long_size"] + " (expected 4)")
        }
        if ($winConst["t_prim_max_size"] -ne 8) {
            Add-Problem ("default Win64 max_align_t size=" + $winConst["t_prim_max_size"] + " (expected 8)")
        }
        $winStructs = Get-Structs $winLines
        if (-not $winStructs.ContainsKey("S1") -or $winStructs["S1"].body -ne "i8, i32, i32, ptr") {
            Add-Problem ("default Win64 %struct.S1 changed: {" + $winStructs["S1"].body + "}")
        }
        if (-not $winStructs.ContainsKey("Al") -or $winStructs["Al"].body -ne "i8, i64, i8") {
            Add-Problem ("default Win64 %struct.Al changed: {" + $winStructs["Al"].body + "}")
        }
    }

    # --- -c emits an ELF object for linux-x64 ----------------------------------
    $objPath = Join-Path $runDir "vyn_linux.o"
    $obj = Invoke-Exe $driverPath @("--platform", "linux-x64", "-c", $fixtureAbs, "-o", $objPath)
    if ($obj.Exit -ne 0 -or -not (Test-Path -LiteralPath $objPath -PathType Leaf)) {
        Add-Problem ("linux-x64 -c failed (exit " + $obj.Exit + "): " + $obj.Text)
    } elseif ((Get-Item -LiteralPath $objPath).Length -lt 4) {
        Add-Problem "linux-x64 -c produced an empty object"
    } else {
        $b = [System.IO.File]::ReadAllBytes($objPath)
        if ($b[0] -ne 0x7F -or $b[1] -ne 0x45 -or $b[2] -ne 0x4C -or $b[3] -ne 0x46) {
            Add-Problem "linux-x64 -c object is not ELF"
        }
    }

    if ($problems.Count -ne 0) {
        Write-Output ("o6b_m1: FAILED  problems=" + $problems.Count)
        $shown = 0
        foreach ($p in $problems) {
            if ($shown -ge $MaxReport) {
                Write-Output ("  ... " + ($problems.Count - $shown) + " more")
                break
            }
            Write-Output ("  " + $p)
            $shown++
        }
        exit 1
    }

    Write-Output ("o6b_m1: PASS  constants=" + $refConst.Count +
                  " structs=" + $expectedStructs.Count +
                  " triple=x86_64-unknown-linux-gnu elf=ok win64_default=ok")
    exit 0
}
finally {
    if (Test-Path -LiteralPath $runDir) {
        Remove-Item -LiteralPath $runDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
