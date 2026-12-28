# selfhost/i8_provenance.ps1 - I8: unverified provenance notes + escape lint.
#
# Runs a built driver with --hir over the selfhost/i8 fixtures and checks:
#   * --audit-provenance attaches notes to real B1 borrow errors, listing every
#     unverified block on the value's dataflow chain in order (including the
#     callee summary line for a call);
#   * cast / member / element / call-without-summary clear the marks (no note);
#   * --audit-provenance only adds notes: exit code, HIR dump and diagnostics
#     are otherwise byte-for-byte the same, and it is silent without an error;
#   * --warn-unverified-escape is opt-in: it warns for escapes (assignment to
#     an outer variable, return of a value) inside unverified, leaves the exit
#     code and HIR output unchanged, and warns nothing when off.
#
# Usage (from the repository root):
#   pwsh -NoProfile -File selfhost/i8_provenance.ps1 -Driver <stage1>\vyn_selfhost.exe

param(
    [Parameter(Mandatory=$true)][string]$Driver
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $Driver -PathType Leaf)) {
    Write-Output ("FAILED: driver not found: " + $Driver)
    exit 1
}
$driverPath = (Resolve-Path -LiteralPath $Driver).Path
$repo = Split-Path $PSScriptRoot -Parent
Set-Location $repo

$dataflow = "selfhost/i8/notes_dataflow.vyn"
$summary = "selfhost/i8/notes_summary.vyn"
$lint = "selfhost/i8/lint_ok.vyn"
$noNote = @(
    "selfhost/i8/no_note_cast.vyn",
    "selfhost/i8/no_note_member.vyn",
    "selfhost/i8/no_note_element.vyn",
    "selfhost/i8/no_note_call.vyn"
)
foreach ($f in (@($dataflow, $summary, $lint) + $noNote)) {
    if (-not (Test-Path -LiteralPath $f -PathType Leaf)) {
        Write-Output ("FAILED: fixture not found: " + $f)
        exit 1
    }
}

$problems = New-Object System.Collections.Generic.List[string]

function Strip-Ansi([string]$s) {
    return [regex]::Replace($s, "\x1b\[[0-9;]*m", "")
}

function Invoke-Driver([string[]]$extra) {
    $argv = @($extra)
    $tag = [System.Guid]::NewGuid().ToString("N")
    $outTmp = [System.IO.Path]::Combine([System.IO.Path]::GetTempPath(), "vyn_i8_out_" + $tag + ".txt")
    $errTmp = [System.IO.Path]::Combine([System.IO.Path]::GetTempPath(), "vyn_i8_err_" + $tag + ".txt")
    $ErrorActionPreference = "Continue"
    & $driverPath @argv 1> $outTmp 2> $errTmp
    $rc = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    $outLines = @()
    $errLines = @()
    if (Test-Path -LiteralPath $outTmp) {
        $outLines = @([System.IO.File]::ReadAllLines($outTmp) | ForEach-Object { Strip-Ansi "$_" })
        Remove-Item -LiteralPath $outTmp -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path -LiteralPath $errTmp) {
        $errLines = @([System.IO.File]::ReadAllLines($errTmp) | ForEach-Object { Strip-Ansi "$_" })
        Remove-Item -LiteralPath $errTmp -Force -ErrorAction SilentlyContinue
    }
    return @{ Exit = $rc; Out = $outLines; Err = $errLines; Lines = @($outLines + $errLines) }
}

function Get-LineNumber([string]$path, [string]$pattern) {
    $n = 1
    foreach ($l in (Get-Content -LiteralPath $path)) {
        if ($l -match $pattern) { return $n }
        $n++
    }
    return -1
}

function Test-SameLines([string[]]$a, [string[]]$b) {
    if ($a.Count -ne $b.Count) { return $false }
    for ($i = 0; $i -lt $a.Count; $i++) {
        if ($a[$i] -cne $b[$i]) { return $false }
    }
    return $true
}

function Remove-Notes([string[]]$lines) {
    return @($lines | Where-Object { $_ -notmatch '^note: ' })
}

function Remove-Warnings([string[]]$lines) {
    return @($lines | Where-Object { $_ -notmatch ':\d+:\d+: warning: ' })
}

function Get-NotesAfter([string[]]$lines, [int]$idx) {
    $res = @()
    $j = $idx + 1
    while ($j -lt $lines.Count -and $lines[$j] -match '^note: ') {
        $res += $lines[$j]
        $j++
    }
    return $res
}

$borrowMsg = "cannot create a second mutable reference to 'y'"
$notePrefix = 'note: this value passed through an `unverified` block at '
$respMsg = "note: the ownership assumptions made there are the programmer's responsibility"
$warnMsg = 'warning: a value escapes an `unverified` block; the ownership assumptions made there are the programmer''s responsibility'

function Check-NoteBlock([string]$tag, [string[]]$notes, [string]$file, [int[]]$lines) {
    $want = $lines.Count + 1
    if ($notes.Count -ne $want) {
        $problems.Add($tag + ": expected " + $want + " note lines, saw " + $notes.Count)
        return
    }
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $wantLine = $notePrefix + $file + ":" + $lines[$i]
        if (-not $notes[$i].Equals($wantLine)) {
            $problems.Add($tag + ": note " + $i + " expected '" + $wantLine + "', saw '" + $notes[$i] + "'")
        }
    }
    if (-not $notes[$lines.Count].Equals($respMsg)) {
        $problems.Add($tag + ": missing responsibility note, saw '" + $notes[$lines.Count] + "'")
    }
}

# --- 1. dataflow notes: multiple blocks in order + nested outer->inner -------
$chain1 = Get-LineNumber $dataflow 'I8: chain1'
$chain2 = Get-LineNumber $dataflow 'I8: chain2'
$nestedOuter = Get-LineNumber $dataflow 'I8: nested_outer'
$nestedInner = Get-LineNumber $dataflow 'I8: nested_inner'
if ($chain1 -lt 0 -or $chain2 -lt 0 -or $nestedOuter -lt 0 -or $nestedInner -lt 0) {
    $problems.Add("could not locate dataflow fixture markers")
}
$dfOn = Invoke-Driver @($dataflow, "--hir", "--audit-provenance")
$dfOff = Invoke-Driver @($dataflow, "--hir")
if ($dfOn.Exit -eq 0) { $problems.Add("dataflow fixture accepted with --audit-provenance") }
if ($dfOff.Exit -eq 0) { $problems.Add("dataflow fixture accepted without --audit-provenance") }
if ($dfOn.Exit -ne $dfOff.Exit) {
    $problems.Add("--audit-provenance changed the dataflow exit code (" + $dfOff.Exit + " -> " + $dfOn.Exit + ")")
}
$dfErrIdx = @()
for ($i = 0; $i -lt $dfOn.Lines.Count; $i++) {
    if ($dfOn.Lines[$i].Contains($borrowMsg)) { $dfErrIdx += $i }
}
if ($dfErrIdx.Count -ne 2) {
    $problems.Add("dataflow fixture: expected 2 borrow errors, saw " + $dfErrIdx.Count)
} else {
    Check-NoteBlock "dataflow/chain" @(Get-NotesAfter $dfOn.Lines $dfErrIdx[0]) $dataflow @($chain1, $chain2)
    Check-NoteBlock "dataflow/nested" @(Get-NotesAfter $dfOn.Lines $dfErrIdx[1]) $dataflow @($nestedOuter, $nestedInner)
}
if (@($dfOff.Lines | Where-Object { $_ -match '^note: ' }).Count -ne 0) {
    $problems.Add("dataflow fixture printed note lines without --audit-provenance")
}
if (-not (Test-SameLines (Remove-Notes $dfOn.Lines) $dfOff.Lines)) {
    $problems.Add("--audit-provenance changed output other than note lines on the dataflow fixture")
}

# --- 2. summary callee: the callee's unverified block line is carried --------
$sumBlock = Get-LineNumber $summary 'I8: summary_block'
if ($sumBlock -lt 0) { $problems.Add("could not locate summary fixture marker") }
$sumOn = Invoke-Driver @($summary, "--hir", "--audit-provenance")
$sumOff = Invoke-Driver @($summary, "--hir")
if ($sumOn.Exit -eq 0 -or $sumOff.Exit -eq 0) { $problems.Add("summary fixture was accepted") }
if ($sumOn.Exit -ne $sumOff.Exit) {
    $problems.Add("--audit-provenance changed the summary exit code")
}
$sumErrIdx = @()
for ($i = 0; $i -lt $sumOn.Lines.Count; $i++) {
    if ($sumOn.Lines[$i].Contains($borrowMsg)) { $sumErrIdx += $i }
}
if ($sumErrIdx.Count -ne 1) {
    $problems.Add("summary fixture: expected 1 borrow error, saw " + $sumErrIdx.Count)
} else {
    Check-NoteBlock "summary/caller" @(Get-NotesAfter $sumOn.Lines $sumErrIdx[0]) $summary @($sumBlock)
}
if (@($sumOff.Lines | Where-Object { $_ -match '^note: ' }).Count -ne 0) {
    $problems.Add("summary fixture printed note lines without --audit-provenance")
}
if (-not (Test-SameLines (Remove-Notes $sumOn.Lines) $sumOff.Lines)) {
    $problems.Add("--audit-provenance changed output other than note lines on the summary fixture")
}

# --- 3. marks cleared by cast / member / element / unknown call -> no note ---
foreach ($f in $noNote) {
    $on = Invoke-Driver @($f, "--hir", "--audit-provenance")
    $off = Invoke-Driver @($f, "--hir")
    if ($on.Exit -eq 0 -or $off.Exit -eq 0) { $problems.Add($f + ": borrow error was accepted") }
    if ($on.Exit -ne $off.Exit) { $problems.Add($f + ": --audit-provenance changed the exit code") }
    $errs = @($on.Lines | Where-Object { $_.Contains($borrowMsg) })
    if ($errs.Count -lt 1) { $problems.Add($f + ": missing borrow error") }
    if (@($on.Lines | Where-Object { $_ -match '^note: ' }).Count -ne 0) {
        $problems.Add($f + ": unexpected provenance note after a mark-clearing expression")
    }
    if (-not (Test-SameLines $on.Lines $off.Lines)) {
        $problems.Add($f + ": --audit-provenance changed the failed-run output")
    }
}

# --- 4. opt-in escape lint: warnings only, exit 0, HIR unchanged ------------
$lintRet = Get-LineNumber $lint 'I8: lint_return'
$lintAsg = Get-LineNumber $lint 'I8: lint_assign'
if ($lintRet -lt 0 -or $lintAsg -lt 0) { $problems.Add("could not locate lint fixture markers") }
$wOn = Invoke-Driver @($lint, "--hir", "--warn-unverified-escape")
$wOff = Invoke-Driver @($lint, "--hir")
if ($wOn.Exit -ne 0) { $problems.Add("lint fixture failed with --warn-unverified-escape (exit " + $wOn.Exit + ")") }
if ($wOff.Exit -ne 0) { $problems.Add("lint fixture failed without --warn-unverified-escape (exit " + $wOff.Exit + ")") }
$warns = @($wOn.Lines | Where-Object { $_ -match ': warning: ' })
if ($warns.Count -ne 2) {
    $problems.Add("lint fixture: expected 2 warnings, saw " + $warns.Count)
} else {
    $want0 = $lint + ":" + $lintRet + ":"
    $want1 = $lint + ":" + $lintAsg + ":"
    if (-not ($warns[0].Contains($want0) -and $warns[0].Contains($warnMsg))) {
        $problems.Add("lint fixture: first warning expected at line " + $lintRet + ", saw '" + $warns[0] + "'")
    }
    if (-not ($warns[1].Contains($want1) -and $warns[1].Contains($warnMsg))) {
        $problems.Add("lint fixture: second warning expected at line " + $lintAsg + ", saw '" + $warns[1] + "'")
    }
}
if (@($wOff.Lines | Where-Object { $_ -match ': warning: ' }).Count -ne 0) {
    $problems.Add("lint fixture warned without --warn-unverified-escape")
}
if (@($wOn.Lines | Where-Object { $_ -match '^note: ' }).Count -ne 0) {
    $problems.Add("lint fixture printed provenance notes on a clean compile")
}
if (-not (Test-SameLines (Remove-Warnings $wOn.Lines) $wOff.Lines)) {
    $problems.Add("--warn-unverified-escape changed the HIR output")
}

# --- 5. lint flag is additive on a rejected file too -------------------------
$sumAll = Invoke-Driver @($summary, "--hir", "--audit-provenance", "--warn-unverified-escape")
if ($sumAll.Exit -ne $sumOn.Exit) {
    $problems.Add("--warn-unverified-escape changed the rejected exit code")
}
if (-not (Test-SameLines (Remove-Warnings $sumAll.Lines) $sumOn.Lines)) {
    $problems.Add("--warn-unverified-escape changed the rejected output other than warnings")
}

Write-Output ("I8 provenance: dataflow_notes={0} summary_notes={1} lint_warnings={2}" -f $dfErrIdx.Count, $sumErrIdx.Count, $warns.Count)
if ($problems.Count -gt 0) {
    foreach ($p in $problems) { Write-Output ("  FAIL: " + $p) }
    Write-Output ("FAILED: " + $problems.Count + " provenance problem(s)")
    exit 1
}
Write-Output "I8 PROVENANCE PASS"
exit 0
