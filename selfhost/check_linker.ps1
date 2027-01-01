# selfhost/check_linker.ps1 - W2: direct lld-link smoke check.
#
# Checks that the self-hosted driver compiles and runs user programs when
# `VYN_LINKER` points at `lld-link.exe` (the direct COFF link path added in
# W2/0.7.7), without asking a compiler driver (clang++) to link.
#
# Fixtures:
#   164_printf_basic.vyn  normal program  -> prints "n = 42", exit 0
#   244_import_c.vyn      import c        -> exit 42 (headers need clang++)
#   243_import_cpp.vyn    import cpp      -> exit 42 (headers need clang++)
#
# The header fixtures are skipped when no C/C++ compiler (clang++/clang) is on
# PATH (or next to the driver's LLVM root); the normal fixture still runs.
#
# When no lld-link is available the script prints SKIP and exits 0: W2 asks
# for this check when lld is installed on the machine.
#
# Usage (from the repository root, after selfhost/build.ps1 built a stage 1):
#   pwsh -NoProfile -File selfhost/check_linker.ps1 -Driver <stage1>\vyn_selfhost.exe `
#       -Runtime <run>\rt.obj -TempRoot C:\scratch\w2link
#
# Nothing is written into the repository working tree.

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$Runtime = "",
    [string]$VymDir = "",
    [string]$Linker = "",
    [string]$TempRoot = ""
)

$ErrorActionPreference = "Stop"

function Fail([string]$message) {
    Write-Output ("FAIL: " + $message)
    exit 1
}

if (-not (Test-Path -LiteralPath $Driver)) { Fail ("driver not found: " + $Driver) }
$driverPath = (Resolve-Path -LiteralPath $Driver).Path
$driverDir = Split-Path $driverPath -Parent

$rtUsed = $Runtime
if (-not $rtUsed) { $rtUsed = $env:VYNRT_LIB_PATH }
if (-not $rtUsed -or -not (Test-Path -LiteralPath $rtUsed)) {
    Fail ("runtime object not found: " + $rtUsed)
}
$rtUsed = (Resolve-Path -LiteralPath $rtUsed).Path
$env:VYNRT_LIB_PATH = $rtUsed

$vymUsed = ""
if ($VymDir -ne "") {
    if (-not (Test-Path -LiteralPath $VymDir)) { Fail ("vym dir not found: " + $VymDir) }
    $vymUsed = (Resolve-Path -LiteralPath $VymDir).Path
}

# Locate lld-link the way the driver does: explicit -Linker, VYN_LINKER (when
# it names lld-link), a bundled copy next to the driver, PATH, then LLVM_ROOT.
$lld = $Linker
if (-not $lld) {
    $envLk = $env:VYN_LINKER
    if ($envLk -and (((Split-Path $envLk -Leaf) -replace '\.exe$', '') -ieq "lld-link")) {
        $lld = $envLk
    }
}
if (-not $lld) {
    $bundled = Join-Path $driverDir "lld-link.exe"
    if (Test-Path -LiteralPath $bundled) { $lld = $bundled }
}
if (-not $lld) {
    $cmd = Get-Command lld-link -CommandType Application -ErrorAction SilentlyContinue |
           Select-Object -First 1
    if ($cmd) { $lld = $cmd.Source }
}
if (-not $lld) {
    $llvm = $env:LLVM_ROOT
    if (-not $llvm) { $llvm = "D:\Cpp\Clang" }
    $p = Join-Path $llvm "bin\lld-link.exe"
    if (Test-Path -LiteralPath $p) { $lld = $p }
}
if (-not $lld -or -not (Test-Path -LiteralPath $lld)) {
    Write-Output "SKIP: no lld-link found (set -Linker, VYN_LINKER or PATH)"
    exit 0
}
$lld = (Resolve-Path -LiteralPath $lld).Path
$env:VYN_LINKER = $lld

$headerCompiler = $null
foreach ($name in @("clang++", "clang")) {
    $cmd = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue |
           Select-Object -First 1
    if ($cmd) { $headerCompiler = $cmd.Source; break }
}
if (-not $headerCompiler) {
    $llvm = $env:LLVM_ROOT
    if (-not $llvm) { $llvm = "D:\Cpp\Clang" }
    foreach ($name in @("clang++.exe", "clang.exe")) {
        $p = Join-Path $llvm ("bin\" + $name)
        if (Test-Path -LiteralPath $p) { $headerCompiler = $p; break }
    }
}

$tempBase = $TempRoot
if ($tempBase -eq "") { $tempBase = [System.IO.Path]::GetTempPath() }
New-Item -ItemType Directory -Force -Path $tempBase | Out-Null
$runDir = Join-Path $tempBase ("w2link_" + (Get-Date -Format "yyyyMMdd_HHmmss_fff") + "_" + $PID)
New-Item -ItemType Directory -Force -Path $runDir | Out-Null

$repo = Split-Path $PSScriptRoot -Parent
$corpus = Join-Path $repo "selfhost\corpus\codegen"
if (-not (Test-Path -LiteralPath $corpus)) { Fail ("corpus not found: " + $corpus) }

$cases = @(
    @{ File = "164_printf_basic.vyn"; Header = $false; Stdout = "n = 42"; Exit = 0 },
    @{ File = "244_import_c.vyn";     Header = $true;  Stdout = "";         Exit = 42 },
    @{ File = "243_import_cpp.vyn";   Header = $true;  Stdout = "";         Exit = 42 }
)

Write-Output ("linker: " + $lld)
if ($headerCompiler) {
    Write-Output ("header compiler: " + $headerCompiler)
} else {
    Write-Output "header compiler: none (import c/cpp fixtures will be skipped)"
}

$pass = 0
$fail = 0
$skipped = 0
foreach ($c in $cases) {
    $src = Join-Path $corpus $c.File
    if (-not (Test-Path -LiteralPath $src)) {
        Write-Output ("SKIP " + $c.File + " (not in corpus)")
        $skipped = $skipped + 1
        continue
    }
    if ($c.Header -and -not $headerCompiler) {
        Write-Output ("SKIP " + $c.File + " (no clang++/clang to compile headers)")
        $skipped = $skipped + 1
        continue
    }
    $exe = Join-Path $runDir ($c.File -replace '\.vyn$', '.exe')
    Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
    $drvArgs = @($src, "-o", $exe)
    if ($vymUsed -ne "") { $drvArgs = @("-I", $vymUsed) + $drvArgs }
    $compileOut = (& $driverPath @drvArgs 2>&1 | Out-String)
    $compileRc = $LASTEXITCODE
    if ($compileRc -ne 0 -or -not (Test-Path -LiteralPath $exe)) {
        Write-Output ("FAIL " + $c.File + " (compile exit " + $compileRc + ")")
        Write-Output $compileOut
        $fail = $fail + 1
        continue
    }
    $runOut = (& $exe 2>&1 | Out-String)
    $runRc = $LASTEXITCODE
    $norm = $runOut.Trim() -replace "`r`n", "`n"
    $want = $c.Stdout.Trim()
    if ($runRc -eq $c.Exit -and $norm -eq $want) {
        Write-Output ("PASS " + $c.File + " (exit " + $runRc + ")")
        $pass = $pass + 1
    } else {
        Write-Output ("FAIL " + $c.File + " (run exit " + $runRc + ", expected " +
                      $c.Exit + "; stdout [" + $norm + "], expected [" + $want + "])")
        $fail = $fail + 1
    }
}

Write-Output ("W2 linker check: PASS " + $pass + " / " + ($pass + $fail) +
              " (skipped " + $skipped + ")")
if ($fail -ne 0) { exit 1 }
Write-Output "PASS: VYN_LINKER=lld-link direct link works"
exit 0
