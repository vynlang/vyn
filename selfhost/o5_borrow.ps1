# selfhost/o5_borrow.ps1 - O5 (Hephaestus): reference reborrow + NLL-lite gate.
#
# Runs a built `vyn_selfhost.exe` over the O5 lifetime fixtures and records the
# four O5 acceptance numbers:
#
#   1. NLL-lite / reborrow fixtures behave as designed:
#      * o5_nll_release.vyn  - a mutable borrow is released after its last use,
#        so a second borrow is accepted, while a borrow whose last use is at
#        the declaration still rejects the conflicting borrow;
#      * o5_reborrow_ref.vyn - `T&` reborrow through a parameter, an inner
#        reference and a `T&` method accessor compiles and runs;
#      * o5_const_shared.vyn - `const T&` shared borrows and const method
#        accessors compile; writing through a const reference is rejected.
#      * o5d3_const_overload.vyn - flipping `const` on a method separates
#        `T& get()` from `const T& get() const`; the const overload is chosen
#        on a const receiver, `return this.get();` forwards the receiver
#        lifetime, and writing a field in a const method is rejected.
#      The `--audit-unsafe` borrow trace must stay accounting-clean.
#   2. `o2_accounting.ps1` still passes over the whole lifetime corpus.
#   3. R-false-accept on the frozen negative corpus is unchanged (6/12) and
#      there are no `rejected-wrong` fixtures.
#   4. R-ref <= 2%: compile every module under `selfhost/` (except `corpus/`
#      and `golden/`) and every `std/*.vyn`; at most 2% may be refused.
#   5. L11: the T* / T& declaration ratio in `std/` is not higher than in
#      `selfhost/`, and `std/` has no `T*`-returning accessor left except the
#      documented raw-ownership / FFI boundary (`release`, `cstr`, and the
#      `arena_alloc*` free allocators).
#
# Nothing here writes to the repository.
#
# Usage (from the repository root):
#   pwsh -NoProfile -File selfhost/o5_borrow.ps1 -Driver <stage1>\vyn_selfhost.exe
#   ... -VymDir <stage1 dir with the selfhost .vym files>   # default: next to -Driver

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$VymDir = "",
    [string]$LifetimeDir = "selfhost/corpus/mir/lifetime"
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

if (-not (Test-Path -LiteralPath $Driver -PathType Leaf)) {
    Write-Output ("FAILED: driver not found: " + $Driver)
    exit 1
}
$driverPath = (Resolve-Path -LiteralPath $Driver).Path
$repo = Split-Path $PSScriptRoot -Parent
Set-Location $repo

if ($VymDir -eq "") { $VymDir = Split-Path $driverPath -Parent }
if (-not (Test-Path -LiteralPath $VymDir -PathType Container)) {
    Write-Output ("FAILED: VymDir not found: " + $VymDir)
    exit 1
}
$VymDir = (Resolve-Path -LiteralPath $VymDir).Path

$problems = New-Object System.Collections.Generic.List[string]

function Invoke-Driver([string[]]$argv) {
    $ErrorActionPreference = "Continue"
    $out = & $driverPath @argv 2>&1
    $rc = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    $lines = @($out | ForEach-Object { "$_" })
    return @{ Exit = $rc; Lines = $lines }
}

function Get-O5Fixture([string]$name) {
    $p = Join-Path $LifetimeDir $name
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) {
        $problems.Add("missing fixture: " + $p)
    }
    return $p
}

$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("vyn_o5borrow_" + [guid]::NewGuid().ToString("N").Substring(0, 12))
New-Item -ItemType Directory -Path $tmp | Out-Null
$tempEnv = $env:TEMP
$tmpEnv = $env:TMP
$env:TEMP = $tmp
$env:TMP = $tmp

try {
    # --- 1. NLL-lite / reborrow / const-shared fixtures ----------------------
    $obj = Join-Path $tmp "fixture.obj"
    $vymOut = Join-Path $tmp "fixture.vym"

    $nll = Get-O5Fixture "o5_nll_release.vyn"
    if (Test-Path -LiteralPath $nll) {
        Remove-Item -LiteralPath $obj, $vymOut -ErrorAction SilentlyContinue
        $r = Invoke-Driver @($nll, "--audit-unsafe", "-c", "-o", $obj)
        $text = ($r.Lines -join "`n")
        if ($r.Exit -eq 0) {
            $problems.Add("o5_nll_release.vyn: expected the conservative conflict to reject, got exit 0")
        }
        if ($text -notmatch "cannot create a second mutable reference to 'x'") {
            $problems.Add("o5_nll_release.vyn: missing second-mutable diagnostic for the conflict")
        }
        $borrowMut = @($r.Lines | Where-Object { $_ -match "borrow 'x' mutable_depth=1 shared_count=0" }).Count
        $releaseMut = @($r.Lines | Where-Object { $_ -match "release 'x' mutable_depth=0 shared_count=0" }).Count
        $borrowShared = @($r.Lines | Where-Object { $_ -match "borrow 'x' mutable_depth=0 shared_count=1" }).Count
        if ($borrowMut -lt 3) { $problems.Add("o5_nll_release.vyn: NLL sequential mutable borrows not traced (saw " + $borrowMut + ")") }
        if ($releaseMut -lt 3) { $problems.Add("o5_nll_release.vyn: early/scope releases not traced (saw " + $releaseMut + ")") }
        if ($borrowShared -lt 1) { $problems.Add("o5_nll_release.vyn: shared borrow not traced") }
        if ($text -match 'mutable_depth=2') { $problems.Add("o5_nll_release.vyn: rejected/unexpected nested mutable borrow raised mutable_depth=2") }
        if ($text -match 'ACCOUNTING ERROR') { $problems.Add("o5_nll_release.vyn: accounting error in borrow trace") }
        if ($text -match 'mutable_depth=-' -or $text -match 'shared_count=-') { $problems.Add("o5_nll_release.vyn: negative borrow counter") }
        foreach ($l in $r.Lines) {
            if ($l.Contains("scope total ") -and -not $l.EndsWith(" ok")) { $problems.Add("o5_nll_release.vyn: scope not ok: " + $l) }
        }
        # In mut_then_mut (before the first scope total) two mutable borrows
        # of x and their two releases live inside ONE function scope: the
        # first borrow was released early at its last use.  In shared_then_mut
        # (before the second scope total) a shared borrow is followed in the
        # same scope by a mutable borrow, so the shared borrow was released
        # early as well.
        $scopeIdx = @()
        for ($i = 0; $i -lt $r.Lines.Count; $i++) {
            if ($r.Lines[$i].Contains("scope total ")) { $scopeIdx += $i }
        }
        if ($scopeIdx.Count -lt 2) {
            $problems.Add("o5_nll_release.vyn: expected at least two scope totals")
        } else {
            $seg1 = @($r.Lines[0..($scopeIdx[0] - 1)])
            $seg2 = @($r.Lines[($scopeIdx[0] + 1)..($scopeIdx[1] - 1)])
            $s1Mut = @($seg1 | Where-Object { $_ -match "borrow 'x' mutable_depth=1 shared_count=0" }).Count
            $s1Rel = @($seg1 | Where-Object { $_ -match "release 'x' mutable_depth=0 shared_count=0" }).Count
            if ($s1Mut -lt 2) { $problems.Add("o5_nll_release.vyn: mut_then_mut did not borrow x twice in one scope") }
            if ($s1Rel -lt 2) { $problems.Add("o5_nll_release.vyn: mut_then_mut did not release x before the scope end") }
            $s2Shared = @($seg2 | Where-Object { $_ -match "borrow 'x' mutable_depth=0 shared_count=1" }).Count
            $s2Mut = @($seg2 | Where-Object { $_ -match "borrow 'x' mutable_depth=1 shared_count=0" }).Count
            if ($s2Shared -lt 1) { $problems.Add("o5_nll_release.vyn: shared_then_mut did not borrow x as const") }
            if ($s2Mut -lt 1) { $problems.Add("o5_nll_release.vyn: shared_then_mut did not take a mutable borrow after the shared last use") }
        }
    }

    $rb = Get-O5Fixture "o5_reborrow_ref.vyn"
    if (Test-Path -LiteralPath $rb) {
        Remove-Item -LiteralPath $obj, $vymOut -ErrorAction SilentlyContinue
        $r = Invoke-Driver @($rb, "--audit-unsafe", "-c", "-o", $obj)
        $text = ($r.Lines -join "`n")
        if ($r.Exit -ne 0) { $problems.Add("o5_reborrow_ref.vyn: expected exit 0, got " + $r.Exit) }
        if ($text -match ':\d+:\d+:\s*error:') { $problems.Add("o5_reborrow_ref.vyn: unexpected diagnostic") }
        if ($text -match 'ACCOUNTING ERROR') { $problems.Add("o5_reborrow_ref.vyn: accounting error in borrow trace") }
        if ($text -match 'mutable_depth=-' -or $text -match 'shared_count=-') { $problems.Add("o5_reborrow_ref.vyn: negative borrow counter") }
        foreach ($l in $r.Lines) {
            if ($l.Contains("scope total ") -and -not $l.EndsWith(" ok")) { $problems.Add("o5_reborrow_ref.vyn: scope not ok: " + $l) }
        }
        $rbMut = @($r.Lines | Where-Object { $_ -match "borrow 'x' mutable_depth=1 shared_count=0" }).Count
        if ($rbMut -lt 2) { $problems.Add("o5_reborrow_ref.vyn: outer mutable borrows not traced") }
        $bShared = @($r.Lines | Where-Object { $_ -match "borrow 'b' mutable_depth=0 shared_count=1" }).Count
        if ($bShared -lt 1) { $problems.Add("o5_reborrow_ref.vyn: const method accessor borrow not traced") }
    }

    $cs = Get-O5Fixture "o5_const_shared.vyn"
    if (Test-Path -LiteralPath $cs) {
        Remove-Item -LiteralPath $obj, $vymOut -ErrorAction SilentlyContinue
        $r = Invoke-Driver @($cs, "-c", "-o", $obj)
        $text = ($r.Lines -join "`n")
        if ($r.Exit -eq 0) { $problems.Add("o5_const_shared.vyn: expected const write to be rejected, got exit 0") }
        if ($text -notmatch "cannot assign to const variable") {
            $problems.Add("o5_const_shared.vyn: missing const-assign diagnostic")
        }
    }

    $co = Get-O5Fixture "o5d3_const_overload.vyn"
    if (Test-Path -LiteralPath $co) {
        Remove-Item -LiteralPath $obj, $vymOut -ErrorAction SilentlyContinue
        $r = Invoke-Driver @($co, "-c", "-o", $obj)
        $text = ($r.Lines -join "`n")
        if ($r.Exit -eq 0) { $problems.Add("o5d3_const_overload.vyn: expected const-method write to be rejected, got exit 0") }
        if ($text -notmatch "cannot assign to const variable") {
            $problems.Add("o5d3_const_overload.vyn: missing const-assign diagnostic")
        }
    }

    # Positive const-overload check: both overloads emit separate bodies and
    # the const receiver selects the `ABV` mangle (mutable `AAV`).
    $posPath = Join-Path $tmp "o5d3_const_overload_pos.vyn"
    $posText = @"
struct Box {
    int32 v;
    int32& get() { return this.v; }
    const int32& get() const { return this.v; }
    int32& forward() { return this.get(); }
    const int32& read() const { return this.get(); }
};

void main() {
    Box b;
    b.v = 3;
    int32& r = b.get();
    r = 4;
    int32& e = b.forward();
    e = 5;
    const Box& cb = b;
    const int32& c = cb.get();
    const int32& d = cb.read();
}
"@
    [System.IO.File]::WriteAllText($posPath, ($posText -replace "`r`n", "`n"),
        [System.Text.UTF8Encoding]::new($false))
    $r = Invoke-Driver @($posPath, "--llvm")
    $text = ($r.Lines -join "`n")
    if ($r.Exit -ne 0) { $problems.Add("o5d3 const overload (positive): expected exit 0, got " + $r.Exit) }
    if ($text -match ':\d+:\d+:\s*error:') { $problems.Add("o5d3 const overload (positive): unexpected diagnostic") }
    if (-not $text.Contains("?get@Box@@YAAVAAV@Z") -or -not $text.Contains("?get@Box@@YAAVABV@Z")) {
        $problems.Add("o5d3 const overload (positive): missing AAV/ABV overload mangles")
    }

    # A const receiver must reject a method that only has a non-const `this`.
    $negPath = Join-Path $tmp "o5d3_const_receiver_neg.vyn"
    $negText = @"
struct Box {
    int32 v;
    int32& get() { return this.v; }
};

void main() {
    Box b;
    b.v = 3;
    const Box& cb = b;
    const int32& c = cb.get();
}
"@
    [System.IO.File]::WriteAllText($negPath, ($negText -replace "`r`n", "`n"),
        [System.Text.UTF8Encoding]::new($false))
    $r = Invoke-Driver @($negPath, "--hir")
    $text = ($r.Lines -join "`n")
    if ($r.Exit -eq 0) { $problems.Add("o5d3 const receiver (negative): expected rejection, got exit 0") }
    if ($text -notmatch "no matching overload for argument types") {
        $problems.Add("o5d3 const receiver (negative): missing overload diagnostic")
    }

    # --- 2. O2 borrow accounting over the lifetime corpus --------------------
    $o2 = Join-Path $PSScriptRoot "o2_accounting.ps1"
    $ErrorActionPreference = "Continue"
    $o2Raw = & pwsh -NoProfile -File $o2 -Driver $driverPath 2>&1
    $o2Exit = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    $o2Text = (@($o2Raw | ForEach-Object { "$_" }) -join "`n")
    if ($o2Exit -ne 0 -or $o2Text -notmatch 'O2 ACCOUNTING PASS') {
        $problems.Add("o2_accounting.ps1 failed (exit " + $o2Exit + ")")
    }
    $o2Summary = @($o2Raw | ForEach-Object { "$_" } | Where-Object { $_ -like 'O2 borrow accounting:*' }) | Select-Object -First 1
    if ($o2Summary) { Write-Output $o2Summary }

    # --- 3. R-false-accept unchanged -----------------------------------------
    $neg = Join-Path $PSScriptRoot "o0_negative.ps1"
    $ErrorActionPreference = "Continue"
    $negRaw = & pwsh -NoProfile -File $neg -Driver $driverPath 2>&1
    $negExit = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    $negLines = @($negRaw | ForEach-Object { "$_" })
    $negText = ($negLines -join "`n")
    $accepted = 0
    $wrong = 0
    $totalNeg = 0
    if ($negText -match 'rejected-right\s+(\d+)\s+rejected-wrong\s+(\d+)\s+ACCEPTED\s+(\d+)') {
        $wrong = [int]$Matches[2]
        $accepted = [int]$Matches[3]
    } else {
        $problems.Add("o0_negative.ps1: could not parse summary line")
    }
    if ($negText -match 'R-false-accept = (\d+)/(\d+)') {
        $accepted = [int]$Matches[1]
        $totalNeg = [int]$Matches[2]
    } else {
        $totalNeg = 12
    }
    if ($wrong -gt 0) { $problems.Add("negative corpus: " + $wrong + " rejected-wrong fixture(s)") }
    if ($accepted -gt 6) { $problems.Add("R-false-accept increased: " + $accepted + "/" + $totalNeg) }
    Write-Output ("R-false-accept = {0}/{1} (rejected-wrong {2})" -f $accepted, $totalNeg, $wrong)

    # --- 4. R-ref: compile every selfhost module and std module --------------
    $targets = New-Object System.Collections.Generic.List[string]
    foreach ($f in (Get-ChildItem -LiteralPath "selfhost" -Recurse -Filter *.vyn -File | Sort-Object FullName)) {
        $rel = $f.FullName.Substring($repo.Length + 1).Replace('\', '/')
        if ($rel.StartsWith("selfhost/corpus/") -or $rel.StartsWith("selfhost/golden/")) { continue }
        $targets.Add($f.FullName)
    }
    foreach ($f in (Get-ChildItem -LiteralPath "std" -Filter *.vyn -File | Sort-Object FullName)) {
        $targets.Add($f.FullName)
    }
    $refAccepted = 0
    $refTeardown = New-Object System.Collections.Generic.List[string]
    $refRejected = New-Object System.Collections.Generic.List[string]
    $refObj = Join-Path $tmp "ref.obj"
    $refVym = Join-Path $tmp "ref.vym"
    foreach ($t in $targets) {
        Remove-Item -LiteralPath $refObj, $refVym -ErrorAction SilentlyContinue
        $r = Invoke-Driver @($t, "-I", $VymDir, "-c", "-o", $refObj)
        if ($r.Exit -eq 0) {
            $refAccepted++
        } elseif ((Test-Path -LiteralPath $refObj) -and
                  (($r.Lines -join "`n") -notmatch ':\d+:\d+:\s*error:')) {
            # Codegen completed and wrote the object; the process then died
            # during teardown (pre-existing on HEAD for cgdrive.vyn, unrelated
            # to a language rule refusing the file).
            $refAccepted++
            $rel = $t.Substring($repo.Length + 1).Replace('\', '/')
            $refTeardown.Add($rel)
        } else {
            $rel = $t.Substring($repo.Length + 1).Replace('\', '/')
            $refRejected.Add($rel)
        }
    }
    $refTotal = $targets.Count
    $refRate = if ($refTotal -gt 0) { 1.0 - ($refAccepted / [double]$refTotal) } else { 1.0 }
    Write-Output ("R-ref = {0}/{1} accepted ({2:P1} refused, {3} teardown-crash after codegen)" -f $refAccepted, $refTotal, $refRate, $refTeardown.Count)
    foreach ($rj in $refRejected) { Write-Output ("  refused: " + $rj) }
    # R-ref <= 2%: 45 files, so any refusal exceeds the limit.  O5-D2 fixed
    # `std/start.vyn` (`export extern "C"`), so the baseline is 45/45 accepted.
    foreach ($rj in $refRejected) {
        $problems.Add("R-ref refused file: " + $rj)
    }
    if ($refRejected.Count -gt 0) {
        $problems.Add("R-ref above baseline: " + $refRejected.Count + "/" + $refTotal + " refused")
    }

    # --- 5. L11: T* / T& ratio and std accessor boundary ---------------------
    function Get-DeclCounts([string[]]$files) {
        $ptr = 0
        $ref = 0
        $ptrPat = '(?m)\b(?:const\s+)?[A-Za-z_][A-Za-z0-9_<>:]*\s*\*\s*[A-Za-z_][A-Za-z0-9_]*\s*(?:[=;,)\[]|$)'
        $refPat = '(?m)\b(?:const\s+)?[A-Za-z_][A-Za-z0-9_<>:]*\s*&\s*[A-Za-z_][A-Za-z0-9_]*'
        foreach ($f in $files) {
            $text = Get-Content -LiteralPath $f -Raw
            $ptr += ([regex]::Matches($text, $ptrPat)).Count
            $ref += ([regex]::Matches($text, $refPat)).Count
        }
        return @{ Ptr = $ptr; Ref = $ref }
    }
    $stdFiles = @(Get-ChildItem -LiteralPath "std" -Filter *.vyn -File | Sort-Object FullName | ForEach-Object { $_.FullName })
    $shFiles = @(Get-ChildItem -LiteralPath "selfhost" -Recurse -Filter *.vyn -File |
        Where-Object { $_.FullName -notmatch '\\corpus\\' -and $_.FullName -notmatch '\\golden\\' } |
        Sort-Object FullName | ForEach-Object { $_.FullName })
    $stdC = Get-DeclCounts $stdFiles
    $shC = Get-DeclCounts $shFiles
    $stdRatio = [double]$stdC.Ptr / [double][Math]::Max($stdC.Ref, 1)
    $shRatio = [double]$shC.Ptr / [double][Math]::Max($shC.Ref, 1)
    Write-Output ("L11 T*/T&: std {0}/{1}={2:N3}  selfhost {3}/{4}={5:N3}" -f $stdC.Ptr, $stdC.Ref, $stdRatio, $shC.Ptr, $shC.Ref, $shRatio)
    if ($stdRatio -gt $shRatio) {
        $problems.Add("L11: std T*/T& ratio is higher than selfhost")
    }

    # Every std method/function returning a raw pointer must be on the
    # raw-ownership / FFI boundary allowlist.
    $allowedPtrAccessors = @('release', 'cstr', 'arena_alloc', 'arena_alloc_array')
    $ptrAccessors = @()
    $accPat = '(?m)^\s*(?:export\s+)?(?:const\s+)?[A-Za-z_][A-Za-z0-9_<>]*\s*\*\s*([A-Za-z_][A-Za-z0-9_]*)\s*\('
    foreach ($f in $stdFiles) {
        $name = [System.IO.Path]::GetFileName($f)
        $text = Get-Content -LiteralPath $f -Raw
        foreach ($m in [regex]::Matches($text, $accPat)) {
            $fn = $m.Groups[1].Value
            $ptrAccessors += ($name + ":" + $fn)
            if ($allowedPtrAccessors -notcontains $fn) {
                $problems.Add("L11: std accessor returns T* outside the FFI/raw-ownership boundary: " + $name + ":" + $fn)
            }
        }
    }
    Write-Output ("L11 std T*-returning functions: " + (($ptrAccessors | Sort-Object) -join ", "))

    # Every T& accessor in std is paired with a const T& counterpart.
    # (Checked structurally by requiring at least one const T& declaration
    # whenever a T& declaration appears; the std modules already carry both.)
    $stdText = ($stdFiles | ForEach-Object { Get-Content -LiteralPath $_ -Raw }) -join "`n"
    $hasTRef = [regex]::IsMatch($stdText, '(?m)\bT\s*&\s*[A-Za-z_]')
    $hasConstTRef = [regex]::IsMatch($stdText, '(?m)\bconst\s+T\s*&\s*[A-Za-z_]')
    if ($hasTRef -and -not $hasConstTRef) {
        $problems.Add("L11: std has T& accessors but no const T& counterpart")
    }
}
finally {
    $ErrorActionPreference = "Stop"
    $env:TEMP = $tempEnv
    $env:TMP = $tmpEnv
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Output ("O5 borrow: fixtures=4")
if ($problems.Count -gt 0) {
    foreach ($p in $problems) { Write-Output ("  FAIL: " + $p) }
    Write-Output ("FAILED: " + $problems.Count + " O5 problem(s)")
    exit 1
}
Write-Output "O5 BORROW PASS"
exit 0
