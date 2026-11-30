# selfhost/audit_unsafe.ps1 - I2: map every `unsafe` site to the escape
# capability classes it actually exercises.
#
#   powershell -NoProfile -File selfhost/audit_unsafe.ps1 -Driver <stage1>\vyn_selfhost.exe
#
# Runs the driver with `--audit-unsafe -c` over the corpus and aggregates the
# `audit:` lines the compiler prints on stderr:
#
#   audit: <file>:<line>:<col> | <class> | <entry point> | <what>
#
# `class` is the audit label from spec/ownership.md section 7: A (raw-op
# privilege), B1 (a borrow/lifetime message that `unverified` would suppress),
# B2 (borrow bookkeeping skipped today), C1 (MIR move guard), C2 (bounds-check
# suppression).  A site can carry several classes; the report keeps one line
# per site.
#
# Nothing here writes to the repository: objects go to a private temp
# directory.  The script exits 0 only when it saw at least one audit line, at
# least one input compiled, no crash, and no driver error; a corpus fixture with
# a real diagnostic is not a failure of the audit, but a run that saw nothing (a
# driver without the flag, an empty corpus, every input failing) is.  Exit 1 is
# a diagnostic; 2/3 are the driver's own usage/IO errors (`app/main.vyn:481,
# :557, :599, :733, :744`); anything else is a crash.  The split is keyed on the
# code, not on the call site: another `return 2;`/`return 3;` still lands in
# `errors` — the risk is the reverse, a new 2/3 that is really a diagnostic
# being called a usage error.  A new code (e.g. `return 4;`) would be counted
# as a crash until it is added here.  `-AllowEmpty` skips the
# three "saw nothing" checks, never the crash/driver-error ones.

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$Corpus = "selfhost/corpus",
    [string]$VymDir = "",
    [string]$Filter = "*.vyn",
    # Comma-separated path fragments; a fixture whose full path contains any of
    # them (case-insensitive) is skipped, e.g. `-Exclude corpus` to audit the
    # compiler: pair it with `-Corpus selfhost`.
    [string]$Exclude = "",
    # I2 second measurement: run the MIR builder on units the HIR builder
    # already rejected, and report every move guard that fires.
    [switch]$MirAfterHir,
    # Accept a run that saw no input, no audit line, or only failures (only for
    # an intentionally empty corpus).  A crash or a driver error (exit 2/3) is
    # never accepted.
    [switch]$AllowEmpty
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $Driver -PathType Leaf)) {
    Write-Output ("FAILED: driver not found: " + $Driver)
    exit 1
}
$driverPath = (Resolve-Path -LiteralPath $Driver).Path
if (-not (Test-Path -LiteralPath $Corpus -PathType Container)) {
    Write-Output ("FAILED: corpus not found: " + $Corpus)
    exit 1
}

$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("vyn_audit_" + [guid]::NewGuid().ToString("N").Substring(0, 12))
New-Item -ItemType Directory -Path $tmp | Out-Null
# The driver writes its temporary .ll through _tempnam(TEMP, "vyn")
# (`app/main.vyn:238-256`); two concurrent audits sharing %TEMP% collide and
# show up as extra failures, so pin TEMP for this run and restore it below.
$tempEnv = $env:TEMP
$tmpEnv = $env:TMP
$env:TEMP = $tmp
$env:TMP = $tmp

$obj = Join-Path $tmp "out.obj"
$sites = @{}
$failed = 0
$diag = 0
$errors = 0
$crashed = 0
$files = @(Get-ChildItem -LiteralPath $Corpus -Filter $Filter -Recurse -File)
if ($Exclude -ne "") {
    $skip = @($Exclude -split "," | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
    $files = @($files | Where-Object {
        $full = $_.FullName
        $hit = $false
        foreach ($frag in $skip) {
            if ($full.IndexOf($frag, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $hit = $true }
        }
        -not $hit
    })
}

try {
    foreach ($f in $files) {
        if (Test-Path -LiteralPath $obj) { Remove-Item -LiteralPath $obj -Force }
        $flag = "--audit-unsafe"
        if ($MirAfterHir) { $flag = "--audit-mir-after-hir-error" }
        $argv = @($f.FullName, $flag, "-c", "-o", $obj)
        foreach ($dir in ($VymDir -split ";")) {
            $d = $dir.Trim()
            if ($d -ne "") { $argv += @("-I", $d) }
        }
        # A native stderr line is an error record to PowerShell; the audit
        # wants both streams as text, so relax the preference for this call.
        $ErrorActionPreference = "Continue"
        $out = & $driverPath @argv 2>&1
        $rc = $LASTEXITCODE
        $ErrorActionPreference = "Stop"
        if ($rc -ne 0) { $failed++ }
        if ($rc -eq 1) { $diag++ }
        elseif ($rc -eq 2 -or $rc -eq 3) { $errors++ }
        elseif ($rc -ne 0) { $crashed++ }
        foreach ($line in $out) {
            $s = "$line"
            if (-not $s.StartsWith("audit: ")) { continue }
            # audit: file:line:col | CLASS | entry | what
            $rest = $s.Substring(7)
            $parts = $rest.Split([char[]]@("|"), 4)
            if ($parts.Length -lt 4) { continue }
            $site = $parts[0].Trim()
            $cls = $parts[1].Trim()
            $what = $parts[3].Trim()
            if (-not $sites.ContainsKey($site)) { $sites[$site] = @{} }
            $sites[$site][$cls] = $what
        }
    }
} finally {
    $ErrorActionPreference = "Stop"
    $env:TEMP = $tempEnv
    $env:TMP = $tmpEnv
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

$counts = @{}
foreach ($site in ($sites.Keys | Sort-Object)) {
    $classes = @($sites[$site].Keys | Sort-Object)
    $cls = $classes -join ","
    $note = ($classes | ForEach-Object { $sites[$site][$_] }) -join "; "
    Write-Output ("{0} | {1} | main | {2}" -f $site, $cls, $note)
    foreach ($c in $classes) {
        if ($counts.ContainsKey($c)) { $counts[$c]++ } else { $counts[$c] = 1 }
    }
}

$order = @("A", "B1", "B2", "C1", "C2")
$summary = ($order | ForEach-Object {
    if ($counts.ContainsKey($_)) { "{0}={1}" -f $_, $counts[$_] } else { "{0}=0" -f $_ }
}) -join " "
$mode = "audit-unsafe"
if ($MirAfterHir) { $mode = "mir-after-hir-error" }
Write-Output ("mode={0} sites={1} files={2} failed={3} diagnostics={4} errors={5} crashed={6} {7}" -f $mode, $sites.Count, $files.Count, $failed, $diag, $errors, $crashed, $summary)

if ($crashed -gt 0) {
    Write-Output ("FAILED: " + $crashed + " input(s) crashed")
    exit 1
}
if ($errors -gt 0) {
    Write-Output ("FAILED: " + $errors + " input(s) hit a driver error (exit 2/3; check -I/-o paths)")
    exit 1
}
if (-not $AllowEmpty) {
    if ($files.Count -eq 0) {
        Write-Output "FAILED: no input file matched"
        exit 1
    }
    if ($failed -eq $files.Count) {
        Write-Output "FAILED: every input failed to compile"
        exit 1
    }
    if ($sites.Count -eq 0) {
        Write-Output "FAILED: no audit line (driver without the flag?)"
        exit 1
    }
}
exit 0
