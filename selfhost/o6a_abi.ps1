# selfhost/o6a_abi.ps1 - O6a (Demeter): MSVC / LLP64 ABI layout gate.
#
# Runs the Vyn layout fixture `selfhost/abi/o6a_abi_layout.vyn` through a built
# `vyn_selfhost.exe`, compiles the C++ reference `selfhost/abi/o6a_abi_ref.cpp`
# for `x86_64-pc-windows-msvc` with clang++, and compares the two outputs line
# for line (sizeof, alignof, field offsets, vptr offsets).
#
# The frozen golden baseline is `selfhost/abi/expected.txt`, produced by the
# C++ reference (the MSVC ABI facts, not whatever the compiler emits today).
# The script also re-runs the C++ reference and fails if its output drifted from
# that baseline, so the golden file cannot silently rot with a clang update.
#
# `-Freeze` rewrites `expected.txt` from the current C++ reference output; use
# it only when the reference itself changed deliberately.
#
# Nothing here writes to the repository unless `-Freeze` is passed; compiler
# output lives in a private temporary directory.
#
# Usage (from the repository root):
#   pwsh -NoProfile -File selfhost/o6a_abi.ps1 -Driver <stage1>\vyn_selfhost.exe
#   ... -Runtime <runDir>\rt.obj -VymDir <std-vym>
#   ... -Clang D:\Cpp\Clang\bin\clang++.exe -TempRoot <dir>
#   ... -Freeze

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$VymDir = "",
    [string]$Runtime = "",
    [string]$Clang = "clang++",
    [string]$TempRoot = "",
    [string]$Expected = "selfhost/abi/expected.txt",
    [string]$Fixture = "selfhost/abi/o6a_abi_layout.vyn",
    [string]$Reference = "selfhost/abi/o6a_abi_ref.cpp",
    [switch]$Freeze,
    [int]$TimeoutSec = 120,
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

$expectedPath = $Expected
if (-not [System.IO.Path]::IsPathRooted($expectedPath)) { $expectedPath = Join-Path $repo $expectedPath }

# --- clang++ (the C++ reference compiler and the driver's linker) --------------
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

if ($VymDir -ne "") {
    if (-not (Test-Path -LiteralPath $VymDir -PathType Container)) { Fail ("VymDir not found: " + $VymDir) }
    $VymDir = (Resolve-Path -LiteralPath $VymDir).Path
}

# --- temporary workspace -------------------------------------------------------
$tempBase = $TempRoot
if ($tempBase -eq "") { $tempBase = [System.IO.Path]::GetTempPath() }
New-Item -ItemType Directory -Force -Path $tempBase | Out-Null
$runDir = Join-Path $tempBase ("o6a_abi_" + [System.Guid]::NewGuid().ToString("N"))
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
    # --- build and run the C++ reference for the MSVC target -------------------
    $refExe = Join-Path $runDir "o6a_abi_ref.exe"
    $ref = Invoke-Exe $clangPath @(
        "-target", "x86_64-pc-windows-msvc",
        "-std=c++17",
        (Join-Path $repo $Reference),
        "-o", $refExe
    )
    if ($ref.Exit -ne 0) {
        Fail ("clang++ failed to build the reference (exit " + $ref.Exit + "):`n" + $ref.Text)
    }
    $refRun = Invoke-Exe $refExe @()
    if ($refRun.Exit -ne 0) {
        Fail ("clang++ reference exited " + $refRun.Exit)
    }
    $refText = Normalize $refRun.Text

    if ($Freeze) {
        $dir = Split-Path $expectedPath -Parent
        if ($dir -ne "" -and -not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Force -Path $dir | Out-Null
        }
        [System.IO.File]::WriteAllText($expectedPath, ($refText + "`n"), [System.Text.UTF8Encoding]::new($false))
        Write-Output ("o6a_abi: froze expected (" + (@($refText -split "`n").Count) + " lines): " + $expectedPath)
    }

    if (-not (Test-Path -LiteralPath $expectedPath -PathType Leaf)) {
        Fail ("expected baseline not found: " + $expectedPath + " (run with -Freeze to create it from the reference)")
    }
    $wantText = Normalize ([System.IO.File]::ReadAllText($expectedPath, [System.Text.Encoding]::UTF8))

    $drift = Line-Diff $wantText $refText $MaxReport
    if ($drift.Bad -ne 0) {
        $msg = "clang++ reference differs from the golden baseline " + $expectedPath +
               " (" + $drift.Bad + " line(s)); review and re-freeze with -Freeze if intended:"
        Write-Output $msg
        foreach ($l in $drift.Lines) { Write-Output $l }
        exit 1
    }

    # --- compile and run the Vyn fixture natively ------------------------------
    $vynExe = Join-Path $runDir "o6a_abi_vyn.exe"
    $vynArgs = @((Join-Path $repo $Fixture), "-o", $vynExe, "--target", "msvc")
    if ($VymDir -ne "") { $vynArgs += @("-I", $VymDir) }
    $compile = Invoke-Exe $driverPath $vynArgs
    if ($compile.Exit -ne 0 -or -not (Test-Path -LiteralPath $vynExe -PathType Leaf)) {
        Write-Output ("FAILED: Vyn fixture compile failed (exit " + $compile.Exit + "):")
        Write-Output $compile.Text
        exit 1
    }
    $vynRun = Invoke-Exe $vynExe @()
    if ($vynRun.Exit -ne 0) {
        Fail ("Vyn fixture exited " + $vynRun.Exit)
    }
    $gotText = Normalize $vynRun.Text

    $diff = Line-Diff $wantText $gotText $MaxReport
    $wantCount = @($wantText -split "`n").Count
    $gotCount = @($gotText -split "`n").Count
    if ($diff.Bad -ne 0) {
        Write-Output ("o6a_abi: FAILED  lines=" + $wantCount + " mismatches=" + $diff.Bad +
                      " (vyn lines=" + $gotCount + ")")
        foreach ($l in $diff.Lines) { Write-Output $l }
        if ($diff.Bad -gt $diff.Lines.Count / 2) {
            Write-Output ("  ... " + ($diff.Bad - [int]($diff.Lines.Count / 2)) + " more")
        }
        exit 1
    }

    Write-Output ("o6a_abi: PASS  lines=" + $wantCount + " mismatches=0  target=x86_64-pc-windows-msvc")
    exit 0
}
finally {
    if (Test-Path -LiteralPath $runDir) {
        Remove-Item -LiteralPath $runDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
