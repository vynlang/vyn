# selfhost/o4_provenance.ps1 - O4 (Hermes): `discard` provenance check.
#
# Runs a built `vyn_selfhost.exe` with `--hir` over the O4 fixtures and checks
# the provenance side-table output (spec/ownership.md 7.6):
#
#   provenance: <file>:<line>:<col> | discard | <fn> | <name> <- <source> ...
#
# A run passes when:
#   * the `discard` fixture compiles, and with `--audit-provenance` prints one
#     `discard` line per `discard` statement: the ident->ident alias chain
#     `b <- a <- r` for `discard b;` and `<expr>` for `discard make(3);`;
#   * without the flag the `discard` fixture prints no `provenance:` line and
#     the remaining output (the HIR dump) is byte-for-byte the same, so the flag
#     only controls display and never changes semantics or diagnostics;
#   * the implicit-drop fixture is rejected with
#     `unused expected value; use 'discard' to ignore it` both with and without
#     the flag, and the flag adds no provenance line to the failed run.
#
# Nothing here writes to the repository.  The driver resolves `import expected`
# through `-VymDir` (when given or found next to the stage-1 driver) and the
# module source through `<repo>/std/expected.vyn` (run from the repo root,
# which this script sets).
#
# Usage (from the repository root):
#   pwsh -NoProfile -File selfhost/o4_provenance.ps1 -Driver <stage1>\vyn_selfhost.exe -VymDir <std-vym>

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$VymDir = "",
    [string]$DiscardFixture = "selfhost/corpus/codegen/o4_expected_discard.vyn",
    [string]$DropFixture = "selfhost/corpus/hir/type/o4_expected_drop_rejected.vyn"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $Driver -PathType Leaf)) {
    Write-Output ("FAILED: driver not found: " + $Driver)
    exit 1
}
$driverPath = (Resolve-Path -LiteralPath $Driver).Path
$repo = Split-Path $PSScriptRoot -Parent
Set-Location $repo

if (-not (Test-Path -LiteralPath $DiscardFixture -PathType Leaf)) {
    Write-Output ("FAILED: discard fixture not found: " + $DiscardFixture)
    exit 1
}
if (-not (Test-Path -LiteralPath $DropFixture -PathType Leaf)) {
    Write-Output ("FAILED: drop fixture not found: " + $DropFixture)
    exit 1
}

$vymUsed = $VymDir
if ($vymUsed -eq "") {
    $auto = Join-Path (Split-Path $driverPath -Parent) "..\std-vym"
    if (Test-Path -LiteralPath $auto -PathType Container) { $vymUsed = (Resolve-Path -LiteralPath $auto).Path }
}
if ($vymUsed -ne "") {
    if (-not (Test-Path -LiteralPath (Join-Path $vymUsed "expected.vym"))) {
        Write-Output ("FAILED: expected.vym not found in -VymDir: " + $vymUsed)
        exit 1
    }
} elseif (-not (Test-Path -LiteralPath (Join-Path $repo "std/expected.vym"))) {
    Write-Output "FAILED: no expected.vym; pass -VymDir <dir with expected.vym>"
    exit 1
}

$problems = New-Object System.Collections.Generic.List[string]

function Invoke-Driver([string[]]$extra) {
    $argv = @($extra)
    if ($vymUsed -ne "") { $argv += @("-I", $vymUsed) }
    $ErrorActionPreference = "Continue"
    $out = & $driverPath @argv 2>&1
    $rc = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    $lines = @($out | ForEach-Object { "$_" })
    return @{ Exit = $rc; Lines = $lines }
}

function Get-LineNumber([string]$path, [string]$pattern) {
    $n = 1
    foreach ($l in (Get-Content -LiteralPath $path)) {
        if ($l -match $pattern) { return $n }
        $n++
    }
    return -1
}

function Remove-Provenance([string[]]$lines) {
    $r = @($lines | Where-Object { $_ -notmatch 'provenance: ' })
    return $r
}

function Test-SameLines([string[]]$a, [string[]]$b) {
    if ($a.Count -ne $b.Count) { return $false }
    for ($i = 0; $i -lt $a.Count; $i++) {
        if ($a[$i] -cne $b[$i]) { return $false }
    }
    return $true
}

# --- 1. discard fixture: flag on ----------------------------------------------
$on = Invoke-Driver @($DiscardFixture, "--hir", "--audit-provenance")
if ($on.Exit -ne 0) {
    $problems.Add("discard fixture failed with --audit-provenance (exit " + $on.Exit + ")")
}
$provLines = @($on.Lines | Where-Object { $_ -match 'provenance: ' })
if ($provLines.Count -ne 2) {
    $problems.Add("expected 2 provenance lines, saw " + $provLines.Count)
}

$lineB = Get-LineNumber $DiscardFixture '^\s*discard b;'
$lineExpr = Get-LineNumber $DiscardFixture '^\s*discard make\(3\);'
if ($lineB -lt 0) { $problems.Add("could not find 'discard b;' in " + $DiscardFixture) }
if ($lineExpr -lt 0) { $problems.Add("could not find 'discard make(3);' in " + $DiscardFixture) }

$filePat = [regex]::Escape($DiscardFixture)
$patB = 'provenance: ' + $filePat + ':' + $lineB + ':\d+ \| discard \| main \| b <- a <- r\s*$'
$patExpr = 'provenance: ' + $filePat + ':' + $lineExpr + ':\d+ \| discard \| main \| <expr>\s*$'
$hitB = @($provLines | Where-Object { $_ -match $patB }).Count
$hitExpr = @($provLines | Where-Object { $_ -match $patExpr }).Count
if ($hitB -lt 1) {
    $problems.Add("missing provenance line for 'discard b;' (line " + $lineB + ", chain b <- a <- r)")
}
if ($hitExpr -lt 1) {
    $problems.Add("missing provenance line for 'discard make(3);' (line " + $lineExpr + ", name <expr>)")
}

# --- 2. discard fixture: flag off (display-only) ------------------------------
$off = Invoke-Driver @($DiscardFixture, "--hir")
if ($off.Exit -ne 0) {
    $problems.Add("discard fixture failed without --audit-provenance (exit " + $off.Exit + ")")
}
if (@($off.Lines | Where-Object { $_ -match 'provenance: ' }).Count -ne 0) {
    $problems.Add("provenance output appeared without --audit-provenance")
}
if (-not (Test-SameLines (Remove-Provenance $on.Lines) (Remove-Provenance $off.Lines))) {
    $problems.Add("--audit-provenance changed the HIR output of the discard fixture")
}

# --- 3. implicit-drop fixture: rejected, flag never changes the diagnostic ----
$dropOn = Invoke-Driver @($DropFixture, "--hir", "--audit-provenance")
$dropOff = Invoke-Driver @($DropFixture, "--hir")
$diag = "unused expected value; use 'discard' to ignore it"
if ($dropOn.Exit -eq 0) { $problems.Add("implicit expected drop was accepted with --audit-provenance") }
if ($dropOff.Exit -eq 0) { $problems.Add("implicit expected drop was accepted without --audit-provenance") }
if ($dropOn.Exit -ne $dropOff.Exit) {
    $problems.Add("--audit-provenance changed the implicit-drop exit code (" + $dropOff.Exit + " -> " + $dropOn.Exit + ")")
}
if (@($dropOn.Lines | Where-Object { $_.Contains($diag) }).Count -lt 1) {
    $problems.Add("implicit-drop diagnostic missing with --audit-provenance")
}
if (@($dropOff.Lines | Where-Object { $_.Contains($diag) }).Count -lt 1) {
    $problems.Add("implicit-drop diagnostic missing without --audit-provenance")
}
if (@($dropOn.Lines | Where-Object { $_ -match 'provenance: ' }).Count -ne 0) {
    $problems.Add("failed implicit-drop run printed a provenance line")
}
if (-not (Test-SameLines (Remove-Provenance $dropOn.Lines) (Remove-Provenance $dropOff.Lines))) {
    $problems.Add("--audit-provenance changed the implicit-drop diagnostic output")
}

Write-Output ("O4 provenance: discard_lines={0} chain='b <- a <- r' expr={1} drop_exit={2}" -f $provLines.Count, $hitExpr, $dropOff.Exit)
if ($problems.Count -gt 0) {
    foreach ($p in $problems) { Write-Output ("  FAIL: " + $p) }
    Write-Output ("FAILED: " + $problems.Count + " provenance problem(s)")
    exit 1
}
Write-Output "O4 PROVENANCE PASS"
exit 0
