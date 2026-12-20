# selfhost/o0_negative.ps1 - O0/O1: run the negative corpus and record what the
# compiler actually does with each program.
#
# Pure PowerShell 7.  Needs a driver (`-Driver <vyn_selfhost.exe>`); unlike
# `o0_audit.ps1` this one compiles, which is why O0 recorded the set as
# `unknown` and O1 fills it in.
#
#   pwsh -NoProfile -File selfhost/o0_negative.ps1 -Driver <stage2>\vyn_selfhost.exe
#   pwsh -NoProfile -File selfhost/o0_negative.ps1 -Driver ... -Update   # rewrite manifest
#
# Every fixture in `selfhost/corpus/negative/` must be REJECTED.  This script
# classifies each one:
#
#   rejected-right   exit != 0 and the diagnostic is about the defect
#   rejected-wrong   exit != 0 but a *different* rule fired (the fixture is
#                    measuring the wrong thing - fix the fixture, not the compiler)
#   accepted         exit == 0 - the compiler accepts a program it must refuse.
#                    This is R-false-accept, the number Olympia exists to reduce.
#
# `rejected-wrong` is the category that matters for honesty: a fixture that is
# rejected because of a typo, or because an unrelated rule fired first, inflates
# the "we catch it" count without anyone catching anything.

param(
    [Parameter(Mandatory = $true)][string]$Driver,
    [string]$Root = "",
    [string]$Mode = "--hir",
    [switch]$Update,
    [switch]$Json
)

$ErrorActionPreference = "Stop"

# The driver writes UTF-8 on all platforms; decode it the same way everywhere
# so the recorded diagnostic (which may contain an em dash) is not mangled by
# the host console code page.
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

if (-not (Test-Path -LiteralPath $Driver -PathType Leaf)) {
    Write-Output ("FAILED: driver not found: " + $Driver)
    exit 1
}
$driverPath = (Resolve-Path -LiteralPath $Driver).Path
if ($Root -eq "") { $Root = (Get-Location).Path }
$Root = (Resolve-Path -LiteralPath $Root).Path

$negDir = Join-Path $Root "selfhost/corpus/negative"
$manifest = Join-Path $negDir "manifest.txt"
if (-not (Test-Path -LiteralPath $manifest -PathType Leaf)) {
    Write-Output "FAILED: no manifest at $manifest"
    exit 1
}

# The defect each fixture is about, and the phrase that proves the RIGHT rule
# fired.  A fixture rejected for any other reason is `rejected-wrong`.
$expect = @{
    'n1_use_after_free'           = @('use after free', 'freed')
    'n2_read_uninit'              = @('must be initialized', 'uninitialized')
    'n3_borrow_escapes_scope'     = @('escapes', 'outlives', 'dangling', 'lifetime')
    'n4_return_local_addr'        = @('escapes', 'outlives', 'dangling', 'lifetime')
    'n5_double_free'              = @('double free', 'freed', 'already freed')
    'n6_use_after_move_unsafe'    = @('moved-out')
    'n7_borrow_then_mutate'       = @('second mutable', 'already borrowed', 'mutable borrow', 'mutably borrowed')
    'n8_deref_null'               = @('null', 'nullptr')
    'n9_bitcast_sizes_differ'     = @('size', 'cast', 'alignment')
    'n10_unverified_borrow_error' = @('moved-out')
    'n11_raw_write_through_ref'   = @('second mutable', 'already borrowed', 'mutable borrow')
    'n12_mixed_ancient_borrows'   = @('second mutable', 'already borrowed', 'mutable borrow')
}

$rows = [System.Collections.Generic.List[object]]::new()
foreach ($f in (Get-ChildItem -LiteralPath $negDir -Filter *.vyn -File | Sort-Object Name)) {
    $out = & $driverPath $f.FullName $Mode 2>&1 | Out-String
    $code = $LASTEXITCODE
    $diag = ''
    foreach ($line in ($out -split "`n")) {
        if ($line -match ':\d+:\d+:\s*(error|warning):\s*(.*)$') {
            $diag = ($Matches[2] -replace '\s+', ' ').Trim()
            break
        }
    }
    $base = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
    $status = ''
    if ($code -eq 0) {
        $status = 'accepted'
    }
    else {
        $pats = $expect[$base]
        $hit = $false
        if ($pats) {
            foreach ($p in $pats) {
                if ($diag -match [regex]::Escape($p)) { $hit = $true; break }
            }
        }
        $status = if ($hit) { 'rejected-right' } else { 'rejected-wrong' }
    }
    $rows.Add([pscustomobject]@{
        File = $f.Name; Base = $base; Status = $status
        Exit = $code; Diagnostic = $diag
    })
}

$accepted = @($rows | Where-Object { $_.Status -eq 'accepted' })
$right = @($rows | Where-Object { $_.Status -eq 'rejected-right' })
$wrong = @($rows | Where-Object { $_.Status -eq 'rejected-wrong' })

if ($Json) {
    [ordered]@{
        driver = $driverPath
        mode = $Mode
        total = $rows.Count
        accepted = $accepted.Count
        rejected_right = $right.Count
        rejected_wrong = $wrong.Count
        false_accept_rate = if ($rows.Count -gt 0) { [Math]::Round($accepted.Count / $rows.Count, 4) } else { 0 }
        rows = @($rows | ForEach-Object { [ordered]@{ file = $_.File; status = $_.Status; exit = $_.Exit; diagnostic = $_.Diagnostic } })
    } | ConvertTo-Json -Depth 4
    exit 0
}

Write-Output ("negative corpus: mode={0} files={1}" -f $Mode, $rows.Count)
Write-Output ("  rejected-right {0}   rejected-wrong {1}   ACCEPTED {2}" -f $right.Count, $wrong.Count, $accepted.Count)
Write-Output ("  R-false-accept = {0}/{1} = {2:P1}  (a program that must be refused, and is not)" -f $accepted.Count, $rows.Count, $(if ($rows.Count -gt 0) { $accepted.Count / $rows.Count } else { 0 }))
Write-Output ""

foreach ($r in $rows) {
    $tag = switch ($r.Status) {
        'accepted' { 'ACCEPT ' }
        'rejected-right' { 'ok     ' }
        default { 'WRONG  ' }
    }
    $d = $r.Diagnostic
    if ($d.Length -gt 78) { $d = $d.Substring(0, 78) }
    Write-Output ("  {0} {1,-32} {2}" -f $tag, $r.File, $d)
}

if ($wrong.Count -gt 0) {
    Write-Output ""
    Write-Output "rejected-wrong: these fixtures are refused by a rule that has nothing to"
    Write-Output "do with the defect they were written for.  The fixture is wrong, not the"
    Write-Output "compiler; fix the fixture before counting it as caught."
}

if ($Update) {
    $lines = [System.Collections.Generic.List[string]]::new()
    foreach ($line in [System.IO.File]::ReadAllLines($manifest)) {
        if ($line.StartsWith('#') -or $line.Trim() -eq '') { $lines.Add($line); continue }
        $cols = $line -split "`t"
        $base = [System.IO.Path]::GetFileNameWithoutExtension($cols[0].Trim())
        $r = $rows | Where-Object { $_.Base -eq $base } | Select-Object -First 1
        if (-not $r) { $lines.Add($line); continue }
        $st = switch ($r.Status) {
            'accepted' { 'accepted' }
            'rejected-right' { 'rejected' }
            default { 'rejected-wrong' }
        }
        $diag = if ($r.Diagnostic -ne '') { $r.Diagnostic } else { '' }
        $lines.Add(($cols[0].Trim() + "`t" + $cols[1].Trim() + "`t" + $st + "`t" + $diag))
    }
    [System.IO.File]::WriteAllText($manifest, (($lines -join "`n") + "`n"), [System.Text.UTF8Encoding]::new($false))
    Write-Output ""
    Write-Output "manifest updated: $manifest"
}

if ($accepted.Count -gt 0) { exit 1 }
exit 0
