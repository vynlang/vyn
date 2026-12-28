# selfhost/o2_accounting.ps1 - O2 (Athena): borrow-counter accounting check.
#
# Runs a built `vyn_selfhost.exe` with `--audit-unsafe -c` over the MIR
# lifetime corpus and checks the `borrow:` trace lines printed by the borrow
# checker (O2):
#
#   borrow: <file> | borrow|release '<name>' mutable_depth=<d> shared_count=<s>
#   borrow: <file> | scope total <before> -> <after> ok
#   borrow: <file> | ACCOUNTING ERROR ...
#
# A run passes when:
#   * no `ACCOUNTING ERROR` line appears and no counter is negative;
#   * every `scope total` line reports `ok`;
#   * the O2 accounting fixture shows the paired symmetry: shared_count
#     reaches 2 and returns to 1 across an inner scope, mutable_depth goes
#     0 -> 1 -> 0 per sequential block, and nested mutable borrows in a
#     nested scope raise the depth to 2 and return it to 1 without
#     resetting the live outer borrow (I9).
#
# Usage (from the repository root):
#   pwsh -NoProfile -File selfhost/o2_accounting.ps1 -Driver <stage1>\vyn_selfhost.exe

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$Corpus = "selfhost/corpus/mir/lifetime"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $Driver -PathType Leaf)) {
    Write-Output ("FAILED: driver not found: " + $Driver)
    exit 1
}
if (-not (Test-Path -LiteralPath $Corpus -PathType Container)) {
    Write-Output ("FAILED: corpus not found: " + $Corpus)
    exit 1
}
$driverPath = (Resolve-Path -LiteralPath $Driver).Path

$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("vyn_o2acct_" + [guid]::NewGuid().ToString("N").Substring(0, 12))
New-Item -ItemType Directory -Path $tmp | Out-Null
$tempEnv = $env:TEMP
$tmpEnv = $env:TMP
$env:TEMP = $tmp
$env:TMP = $tmp
$obj = Join-Path $tmp "out.obj"

$files = @(Get-ChildItem -LiteralPath $Corpus -Filter *.vyn -Recurse -File | Sort-Object FullName)
$problems = New-Object System.Collections.Generic.List[string]
$traces = @{}
$traceTotal = 0
$scopeTotal = 0

try {
    foreach ($f in $files) {
        if (Test-Path -LiteralPath $obj) { Remove-Item -LiteralPath $obj -Force }
        $ErrorActionPreference = "Continue"
        $out = & $driverPath $f.FullName --audit-unsafe -c -o $obj 2>&1
        $ErrorActionPreference = "Stop"
        $lines = @($out | ForEach-Object { "$_" })
        $name = $f.Name
        $traces[$name] = $lines
        foreach ($s in $lines) {
            if (-not $s.StartsWith("borrow: ")) { continue }
            $traceTotal++
            if ($s.Contains("ACCOUNTING ERROR")) { $problems.Add($name + ": " + $s) }
            if ($s -match 'mutable_depth=-' -or $s -match 'shared_count=-') {
                $problems.Add($name + ": negative counter: " + $s)
            }
            if ($s.Contains("scope total ")) {
                $scopeTotal++
                if (-not $s.EndsWith(" ok")) { $problems.Add($name + ": scope not ok: " + $s) }
            }
        }
    }
} finally {
    $ErrorActionPreference = "Stop"
    $env:TEMP = $tempEnv
    $env:TMP = $tmpEnv
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

$sharedFile = "o2_borrow_accounting_shared.vyn"
$mutFile = "o2_borrow_accounting_mut.vyn"
if (-not $traces.ContainsKey($sharedFile)) { $problems.Add("missing fixture: " + $sharedFile) }
if (-not $traces.ContainsKey($mutFile)) { $problems.Add("missing fixture: " + $mutFile) }

if ($traces.ContainsKey($sharedFile)) {
    $t = @($traces[$sharedFile])
    $has2 = @($t | Where-Object { $_ -match "borrow 'x' mutable_depth=0 shared_count=2" }).Count
    $hasBack1 = @($t | Where-Object { $_ -match "release 'x' mutable_depth=0 shared_count=1" }).Count
    $mut1 = @($t | Where-Object { $_ -match "borrow 'x' mutable_depth=1 shared_count=0" }).Count
    if ($has2 -lt 1) { $problems.Add($sharedFile + ": shared_count did not reach 2") }
    if ($hasBack1 -lt 1) { $problems.Add($sharedFile + ": shared_count did not return to 1 after the inner scope") }
    if ($mut1 -lt 2) { $problems.Add($sharedFile + ": mutable_depth 0 -> 1 not seen in both sequential blocks") }
}

if ($traces.ContainsKey($mutFile)) {
    $t = @($traces[$mutFile])
    $diag1 = @($t | Where-Object { $_ -match "cannot create a second mutable reference to 'x'" }).Count
    $diag2 = @($t | Where-Object { $_ -match "cannot assign to 'x'" }).Count
    $depth2 = @($t | Where-Object { $_ -match "borrow 'x' mutable_depth=2" }).Count
    $back1 = @($t | Where-Object { $_ -match "release 'x' mutable_depth=1" }).Count
    if ($depth2 -lt 1) { $problems.Add($mutFile + ": nested mutable borrow did not raise mutable_depth to 2") }
    if ($back1 -lt 1) { $problems.Add($mutFile + ": mutable_depth did not return to 1 after the inner scope") }
    if ($diag1 -gt 0) { $problems.Add($mutFile + ": nested mutable borrow in a nested scope was rejected") }
    if ($diag2 -lt 1) { $problems.Add($mutFile + ": outer borrow did not survive the inner scope (assignment after the block was not rejected)") }
}

Write-Output ("O2 borrow accounting: files={0} borrow_lines={1} scope_lines={2}" -f $files.Count, $traceTotal, $scopeTotal)
if ($problems.Count -gt 0) {
    foreach ($p in $problems) { Write-Output ("  FAIL: " + $p) }
    Write-Output ("FAILED: " + $problems.Count + " accounting problem(s)")
    exit 1
}
if ($traceTotal -eq 0) {
    Write-Output "FAILED: no borrow trace lines (driver without O2 audit?)"
    exit 1
}
Write-Output "O2 ACCOUNTING PASS"
exit 0
