# selfhost/o6a_interop.ps1 - O6a (Demeter): MSVC C++ interop gate.
#
# Acceptance shape settled in O6a (explicitly scoped; see OLYMPIA_PLAN.md
# §O6a and selfhost/O_NOTES.md):
#
#   * A `.cpp` compiled for `x86_64-pc-windows-msvc` directly calls Vyn's
#     `extern "C"` exports (no hand-written C shim).
#   * The C++ mirror declares Vyn's `vector<int32>` layout (32 bytes:
#     data_/len_/cap_/arena_.head_) and reads the fields Vyn wrote.
#   * C++ calls a virtual method through the MSVC vtable Vyn emitted, for
#     both the base implementation and a derived override; the C++ object
#     never names Vyn's mangled method symbol.
#
# It does NOT claim source-level `std::vector` compatibility or direct C++
# member-name binding: Vyn's current MSVC subset keeps the frozen mangling
# (`?name@@Y<ret><params>@Z`, member as free-style with explicit `this`,
# `?0Name...@AE`, `PAV` placeholders) and `std/vector` is not `std::vector`'s
# 24-byte layout.  Reconciling those is deferred until the `std/` layout
# decision and a deliberate, fixture-by-fixture golden re-bless.
#
# The gate compiles `selfhost/abi/o6a_interop_vyn.vyn` to an object with the
# driver, compiles `selfhost/abi/o6a_interop_cpp.cpp` with clang++ for the
# MSVC target, links both with the std module objects (`alloc`, `arena`,
# `vector`) from `-VymDir` and `rt.obj`, runs the executable, and compares
# its stdout with `selfhost/abi/o6a_interop_expected.txt`.
#
# Nothing here writes to the repository; compiler output lives in a private
# temporary directory.
#
# Usage (from the repository root):
#   pwsh -NoProfile -File selfhost/o6a_interop.ps1 -Driver <stage1>\vyn_selfhost.exe
#   ... -Runtime <runDir>\rt.obj -VymDir <std-vym>
#   ... -Clang D:\Cpp\Clang\bin\clang++.exe -TempRoot <dir>

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$VymDir = "",
    [string]$Runtime = "",
    [string]$Clang = "clang++",
    [string]$TempRoot = "",
    [string]$Expected = "selfhost/abi/o6a_interop_expected.txt",
    [string]$VynFixture = "selfhost/abi/o6a_interop_vyn.vyn",
    [string]$CppFixture = "selfhost/abi/o6a_interop_cpp.cpp",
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
if (-not (Test-Path -LiteralPath $VynFixture -PathType Leaf)) { Fail ("Vyn fixture not found: " + $VynFixture) }
if (-not (Test-Path -LiteralPath $CppFixture -PathType Leaf)) { Fail ("C++ fixture not found: " + $CppFixture) }

$expectedPath = $Expected
if (-not [System.IO.Path]::IsPathRooted($expectedPath)) { $expectedPath = Join-Path $repo $expectedPath }
if (-not (Test-Path -LiteralPath $expectedPath -PathType Leaf)) { Fail ("expected baseline not found: " + $expectedPath) }

# --- clang++ (the C++ compiler and the driver's linker) ------------------------
$clangCmd = Get-Command $Clang -CommandType Application -ErrorAction SilentlyContinue |
    Select-Object -First 1
if ($null -eq $clangCmd) { Fail ("clang++ not found: " + $Clang) }
$clangPath = $clangCmd.Source
$env:VYN_LINKER = $clangPath

# --- runtime object ------------------------------------------------------------
$rtUsed = $Runtime
if (-not $rtUsed) { $rtUsed = $env:VYNRT_LIB_PATH }
if (-not $rtUsed) {
    $auto = Join-Path (Split-Path (Split-Path $driverPath -Parent) -Parent) "rt.obj"
    if (Test-Path -LiteralPath $auto -PathType Leaf) { $rtUsed = $auto }
}
if (-not $rtUsed) {
    $auto2 = Join-Path $repo "build\rt.obj"
    if (Test-Path -LiteralPath $auto2 -PathType Leaf) { $rtUsed = $auto2 }
}
if (-not $rtUsed) { Fail "runtime object not found; pass -Runtime <path to rt.obj>" }
if (-not (Test-Path -LiteralPath $rtUsed -PathType Leaf)) { Fail ("runtime object not found: " + $rtUsed) }
$rtUsed = (Resolve-Path -LiteralPath $rtUsed).Path
$env:VYNRT_LIB_PATH = $rtUsed

# --- std module interfaces and objects ----------------------------------------
if ($VymDir -eq "") { Fail "VymDir is required (it holds vector/arena/alloc .vym and .obj)" }
if (-not (Test-Path -LiteralPath $VymDir -PathType Container)) { Fail ("VymDir not found: " + $VymDir) }
$VymDir = (Resolve-Path -LiteralPath $VymDir).Path
foreach ($name in @("vector.vym", "arena.vym", "alloc.vym",
                    "alloc.obj", "arena.obj", "vector.obj")) {
    $p = Join-Path $VymDir $name
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) {
        Fail ("std module artifact missing from VymDir: " + $p)
    }
}

# --- temporary workspace -------------------------------------------------------
$tempBase = $TempRoot
if ($tempBase -eq "") { $tempBase = [System.IO.Path]::GetTempPath() }
New-Item -ItemType Directory -Force -Path $tempBase | Out-Null
$runDir = Join-Path $tempBase ("o6a_interop_" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $runDir | Out-Null

function Invoke-Exe([string]$Exe, [string[]]$Argv) {
    $ErrorActionPreference = "Continue"
    $out = & $Exe @Argv 2>&1
    $rc = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    $lines = @($out | ForEach-Object { "$_" })
    return @{ Exit = $rc; Text = ($lines -join "`n") }
}

function Normalize([string]$Text) {
    if ($null -eq $Text) { return "" }
    return (($Text -replace "`r`n", "`n").TrimEnd("`n"))
}

function Line-Diff([string]$Want, [string]$Got, [int]$Max) {
    $w = @($Want -split "`n")
    $g = @($Got -split "`n")
    $n = [Math]::Max($w.Count, $g.Count)
    $bad = 0
    $lines = New-Object System.Collections.Generic.List[string]
    for ($i = 0; $i -lt $n; $i++) {
        $a = if ($i -lt $w.Count) { $w[$i] } else { "<missing>" }
        $b = if ($i -lt $g.Count) { $g[$i] } else { "<missing>" }
        if ($a -ne $b) {
            $bad++
            if ($lines.Count -lt $Max) {
                $lines.Add(("  line " + ($i + 1) + " expected: " + $a))
                $lines.Add(("  line " + ($i + 1) + " actual:   " + $b))
            }
        }
    }
    return @{ Bad = $bad; Lines = $lines }
}

try {
    $wantText = Normalize ([System.IO.File]::ReadAllText($expectedPath, [System.Text.Encoding]::UTF8))

    # Copy the Vyn fixture into the run directory so the driver's generated
    # module interface does not land in the repository.
    $vynSrc = Join-Path $runDir "o6a_interop_fixture.vyn"
    Copy-Item -LiteralPath (Join-Path $repo $VynFixture) -Destination $vynSrc
    $vynObj = Join-Path $runDir "o6a_interop_vyn.obj"
    $vynCompile = Invoke-Exe $driverPath @(
        $vynSrc, "-c", "-o", $vynObj, "--target", "msvc", "-I", $VymDir
    )
    if ($vynCompile.Exit -ne 0 -or -not (Test-Path -LiteralPath $vynObj -PathType Leaf)) {
        Write-Output ("FAILED: Vyn fixture compile failed (exit " + $vynCompile.Exit + "):")
        Write-Output $vynCompile.Text
        exit 1
    }

    # Compile the C++ mirror for the MSVC target.
    $cppSrc = Join-Path $repo $CppFixture
    $cppObj = Join-Path $runDir "o6a_interop_cpp.obj"
    $cppCompile = Invoke-Exe $clangPath @(
        "-target", "x86_64-pc-windows-msvc", "-std=c++17", "-c",
        $cppSrc, "-o", $cppObj
    )
    if ($cppCompile.Exit -ne 0 -or -not (Test-Path -LiteralPath $cppObj -PathType Leaf)) {
        Write-Output ("FAILED: C++ fixture compile failed (exit " + $cppCompile.Exit + "):")
        Write-Output $cppCompile.Text
        exit 1
    }

    # Link both objects with the std module objects and the runtime.
    $exe = Join-Path $runDir "o6a_interop.exe"
    $link = Invoke-Exe $clangPath @(
        "-target", "x86_64-pc-windows-msvc", "-std=c++17",
        $cppObj, $vynObj,
        (Join-Path $VymDir "alloc.obj"),
        (Join-Path $VymDir "arena.obj"),
        (Join-Path $VymDir "vector.obj"),
        $rtUsed,
        "-o", $exe
    )
    if ($link.Exit -ne 0 -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) {
        Write-Output ("FAILED: interop link failed (exit " + $link.Exit + "):")
        Write-Output $link.Text
        exit 1
    }

    $run = Invoke-Exe $exe @()
    if ($run.Exit -ne 0) {
        Write-Output ("FAILED: interop executable exited " + $run.Exit)
        Write-Output $run.Text
        exit 1
    }
    $gotText = Normalize $run.Text

    $diff = Line-Diff $wantText $gotText $MaxReport
    $wantCount = @($wantText -split "`n").Count
    if ($diff.Bad -ne 0) {
        Write-Output ("o6a_interop: FAILED  lines=" + $wantCount + " mismatches=" + $diff.Bad)
        foreach ($l in $diff.Lines) { Write-Output $l }
        exit 1
    }

    Write-Output ("o6a_interop: PASS  lines=" + $wantCount +
                  "  target=x86_64-pc-windows-msvc  scope=c-abi+layout+vtable")
    exit 0
}
finally {
    if (Test-Path -LiteralPath $runDir) {
        Remove-Item -LiteralPath $runDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
