# selfhost/o0_audit.ps1 - O0 (Zeus): the static measurement gate for Olympia.
#
# Pure PowerShell 7.  No driver, no build, no golden, no C#, no native code:
# one text scan.  It is the "before" number every Olympia campaign is compared
# against (OLYMPIA_PLAN.md, law L3).
#
#   pwsh -NoProfile -File selfhost/o0_audit.ps1
#   pwsh -NoProfile -File selfhost/o0_audit.ps1 -Explain -Top 10
#   pwsh -NoProfile -File selfhost/o0_audit.ps1 -Coverage
#   pwsh -NoProfile -File selfhost/o0_audit.ps1 -Check
#   pwsh -NoProfile -File selfhost/o0_audit.ps1 -Json
#
# Source set: 45 files = 31 under selfhost/{app,codegen,common,hir,mir,parsing}
# + 14 in std/ (std/start.vyn joined in O5-D2).  `corpus/` and `golden/` are
# never counted.
#
# Two things this script gets right that a one-line regex does not:
#
#   1. Strings and comments are masked before braces are counted.  The
#      compiler is full of format strings ("{}", "{}:{}:{}"); a brace inside a
#      string must not open or close a block.
#   2. `unsafe` blocks NEST.  A block inside another block is still a block,
#      so every occurrence is counted; the walk that finds a block's closing
#      brace only measures its extent, it never skips the occurrences inside.
#      Counting by "match the block, then jump past it" loses those children.
#
# Classification is by the text INSIDE each block (N1..N5), so it does not
# depend on the file name.  A block can hit several classes; the class totals
# therefore sum to more than the block count, and that is stated, not hidden.
#
# Law L4' (`// O<n>: <reason>` directly above a block) is measured as a count:
# the Olympia baseline is 0 reasoned out of all blocks, and that number is the
# real denominator of the campaign, not the block total.

param(
    [string]$Root = "",
    [switch]$Explain,
    [switch]$Split,
    [switch]$Coverage,
    [switch]$Json,
    [int]$Top = 0,
    [switch]$Check
)

$ErrorActionPreference = "Stop"

if ($Root -eq "") { $Root = (Get-Location).Path }
$Root = (Resolve-Path -LiteralPath $Root).Path

$dirs = @(
    "selfhost/app", "selfhost/codegen", "selfhost/common",
    "selfhost/hir", "selfhost/mir", "selfhost/parsing", "std"
)
$files = @()
foreach ($d in $dirs) {
    $p = Join-Path $Root $d
    if (Test-Path -LiteralPath $p -PathType Container) {
        $files += @(Get-ChildItem -LiteralPath $p -Filter *.vyn -Recurse -File | Sort-Object FullName)
    }
}
if ($files.Count -eq 0) {
    Write-Output "FAILED: no source files under $Root"
    exit 1
}

# --- masking ----------------------------------------------------------------
# One pass over the text: comments, string literals and char literals become
# spaces; newlines survive so line numbers still line up.
$MaskPattern = '(?s)//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*'''

function Get-Masked([string]$Text) {
    return [regex]::Replace($Text, $MaskPattern, {
        param($m)
        $s = $m.Value
        $sb = [System.Text.StringBuilder]::new($s.Length)
        foreach ($ch in $s.ToCharArray()) {
            if ($ch -eq "`n") { [void]$sb.Append("`n") } else { [void]$sb.Append(' ') }
        }
        return $sb.ToString()
    })
}

# --- per-file scan ----------------------------------------------------------
$allBlocks = [System.Collections.Generic.List[object]]::new()
$fileRows = [System.Collections.Generic.List[object]]::new()

$NCLASS = @(
    @{ Id = 'N1'; Pat = '__vyn_(alloc|free)'; Why = 'manual allocation' }
    @{ Id = 'N2'; Pat = 'this\.u\.';          Why = 'untagged union' }
    @{ Id = 'N3'; Pat = '\(void\*\)';         Why = 'type-erasing cast' }
    @{ Id = 'N4'; Pat = '->';                 Why = 'raw deref / pointer member' }
    @{ Id = 'N5'; Pat = 'require_unsafe';     Why = 'rule-checking' }
)

foreach ($f in $files) {
    $full = $f.FullName
    $rel = $full.Substring($Root.Length + 1).Replace('\', '/')
    $text = [System.IO.File]::ReadAllText($full)
    $masked = Get-Masked $text

    # Line table: starts[i] = index of the first char of line i.
    $starts = [System.Collections.Generic.List[int]]::new()
    $starts.Add(0)
    for ($i = 0; $i -lt $masked.Length; $i++) {
        if ($masked[$i] -eq "`n") { $starts.Add($i + 1) }
    }
    $lineCount = $starts.Count
    $startsArr = $starts.ToArray()

    function Get-LineOf([int]$Pos) {
        $idx = [Array]::BinarySearch($startsArr, $Pos)
        if ($idx -lt 0) { $idx = (-bnot $idx) - 1 }
        if ($idx -lt 0) { $idx = 0 }
        return $idx
    }
    function Get-LineText([int]$Line) {
        $s = $startsArr[$Line]
        $e = if ($Line + 1 -lt $lineCount) { $startsArr[$Line + 1] - 1 } else { $masked.Length }
        if ($e -le $s) { return '' }
        return $masked.Substring($s, $e - $s)
    }

    # Logical lines: a line whose masked form has non-whitespace.
    $logical = 0
    for ($L = 0; $L -lt $lineCount; $L++) {
        if ((Get-LineText $L).Trim() -ne '') { $logical++ }
    }

    $covered = [bool[]]::new($lineCount)
    $unvCovered = [bool[]]::new($lineCount)
    $fileBlockCount = 0

    foreach ($m in [regex]::Matches($masked, '\bunsafe\s*\{')) {
        $open = $m.Index + $m.Length - 1      # position of '{'
        if ($masked[$open] -ne '{') { continue }
        $depth = 0
        $end = $masked.Length - 1
        $found = $false
        for ($j = $open; $j -lt $masked.Length; $j++) {
            $c = $masked[$j]
            if ($c -eq '{') { $depth++ }
            elseif ($c -eq '}') {
                $depth--
                if ($depth -eq 0) { $end = $j; $found = $true; break }
            }
        }
        if (-not $found) { $end = $masked.Length - 1 }

        $startLine = Get-LineOf $m.Index
        $endLine = Get-LineOf $end
        $fileBlockCount++

        $body = $text.Substring($m.Index, [Math]::Min($end - $m.Index + 1, $text.Length - $m.Index))
        $cls = @()
        foreach ($k in $NCLASS) {
            if ($body -match $k.Pat) { $cls += $k.Id }
        }
        $reason = $false
        if ($startLine -gt 0) {
            # O1: the masked copy blanks comments, so read the previous
            # source line from the original text (same line offsets).
            $ps = $startsArr[$startLine - 1]
            $pe = if ($startLine -lt $lineCount) { $startsArr[$startLine] - 1 } else { $text.Length }
            $prev = if ($pe -gt $ps) { $text.Substring($ps, $pe - $ps) } else { '' }
            if ($prev -match '//\s*O\d+\s*:') { $reason = $true }
        }

        $allBlocks.Add([pscustomobject]@{
            File      = $rel
            Line      = $startLine + 1
            EndLine   = $endLine + 1
            Classes   = ($cls -join ',')
            Reason    = $reason
            Size      = $endLine - $startLine + 1
        })

        for ($L = $startLine; $L -le $endLine; $L++) { $covered[$L] = $true }
    }

    foreach ($m in [regex]::Matches($masked, '\bunverified\s*\{')) {
        $open = $m.Index + $m.Length - 1
        if ($masked[$open] -ne '{') { continue }
        $depth = 0
        $end = $masked.Length - 1
        for ($j = $open; $j -lt $masked.Length; $j++) {
            $c = $masked[$j]
            if ($c -eq '{') { $depth++ }
            elseif ($c -eq '}') {
                $depth--
                if ($depth -eq 0) { $end = $j; break }
            }
        }
        $startLine = Get-LineOf $m.Index
        $endLine = Get-LineOf $end
        for ($L = $startLine; $L -le $endLine; $L++) { $unvCovered[$L] = $true }
    }

    $unsafeLines = 0
    $unvLines = 0
    for ($L = 0; $L -lt $lineCount; $L++) {
        if (($covered[$L] -or $unvCovered[$L]) -and (Get-LineText $L).Trim() -ne '') { $unsafeLines++ }
        if ($unvCovered[$L] -and (Get-LineText $L).Trim() -ne '') { $unvLines++ }
    }

    $fileRows.Add([pscustomobject]@{
        File            = $rel
        Blocks          = $fileBlockCount
        Logical         = $logical
        UnsafeLines     = $unsafeLines
        UnverifiedLines = $unvLines
        Coverage        = if ($logical -gt 0) { 1.0 - ($unsafeLines / $logical) } else { 0.0 }
    })
}

# --- negative corpus --------------------------------------------------------
# The negative corpus is the R-false-accept denominator: a frozen set of programs
# that MUST be rejected.  O0 records the set and its consistency; the status
# column is filled by the first driver run (`o0_negative.ps1 -Update`), because
# O0 itself does not build.
#
# Status values (kept in sync with `o0_negative.ps1`):
#   accepted        the compiler accepts it - a FALSE ACCEPT (R-false-accept)
#   rejected        refused by the rule the fixture was written for (correct)
#   rejected-wrong  refused by a DIFFERENT rule (a typo, or a feature that is
#                   not shipped yet).  Not a false accept and not a catch: the
#                   fixture is measuring the wrong thing until it is fixed, so
#                   this status MUST carry the diagnostic that actually fired.
#   unknown         not measured yet
#
# What O0 can check without a compiler is that the set is consistent: every file
# on disk is listed, every listed file exists, every status is one of the four
# known values, and every `rejected-wrong` row names the diagnostic that fired.
# A drifting set is worse than no set, so this is checked, not assumed.
$negDir = Join-Path $Root "selfhost/corpus/negative"
$negManifest = Join-Path $negDir "manifest.txt"
$neg = @{ listed = 0; onDisk = 0; accepted = 0; rejected = 0; wrong = 0; unknown = 0; problems = @() }

if (Test-Path -LiteralPath $negManifest -PathType Leaf) {
    $listed = @{}
    foreach ($line in [System.IO.File]::ReadAllLines($negManifest)) {
        $t = $line.Trim()
        if ($t -eq '' -or $t.StartsWith('#')) { continue }
        $cols = $t -split "`t"
        if ($cols.Count -lt 3) { $neg.problems += "malformed row: $t"; continue }
        $name = $cols[0].Trim()
        $status = $cols[2].Trim()
        $listed[$name] = $status
        $neg.listed++
        switch ($status) {
            'accepted'       { $neg.accepted++ }
            'rejected'       { $neg.rejected++ }
            'rejected-wrong' {
                $neg.wrong++
                if ($cols.Count -lt 4 -or $cols[3].Trim() -eq '') {
                    $neg.problems += "rejected-wrong without a diagnostic: $name"
                }
            }
            'unknown'        { $neg.unknown++ }
            default          { $neg.problems += "unknown status '$status' for $name" }
        }
    }
    $onDisk = @(Get-ChildItem -LiteralPath $negDir -Filter *.vyn -File | ForEach-Object { $_.Name })
    $neg.onDisk = $onDisk.Count
    foreach ($n in $onDisk) {
        if (-not $listed.ContainsKey($n)) { $neg.problems += "on disk, not in manifest: $n" }
    }
    foreach ($n in $listed.Keys) {
        if (-not (Test-Path -LiteralPath (Join-Path $negDir $n) -PathType Leaf)) {
            $neg.problems += "in manifest, missing on disk: $n"
        }
    }
}

# --- aggregate --------------------------------------------------------------
$totalBlocks = $allBlocks.Count
$reasoned = 0
foreach ($b in $allBlocks) { if ($b.Reason) { $reasoned++ } }

$byClass = @{}
foreach ($k in $NCLASS) { $byClass[$k.Id] = 0 }
foreach ($b in $allBlocks) {
    if ($b.Classes -eq '') { continue }
    foreach ($c in ($b.Classes -split ',')) { $byClass[$c]++ }
}

# Site counts (how many times the marker appears), not block counts.  The
# plan's section 0 table is a site count, and the two answer different
# questions: "how many sites must O1 remove" vs "how many blocks are tainted".
# Strings and comments are masked here too, so a marker quoted in a message
# does not inflate the number.
$sitePatterns = [ordered]@{
    N1 = '__vyn_(alloc|free)'
    N2 = 'this\.u\.'
    N3 = '\(void\*\)'
    N4 = '->'
    N5 = 'require_unsafe'
}
$sites = @{}
foreach ($k in $sitePatterns.Keys) { $sites[$k] = 0 }
foreach ($f in $files) {
    $maskedOnly = Get-Masked ([System.IO.File]::ReadAllText($f.FullName))
    foreach ($k in $sitePatterns.Keys) {
        $sites[$k] += ([regex]::Matches($maskedOnly, $sitePatterns[$k])).Count
    }
}

function Get-Sum($rows, [string]$field) {
    $n = 0
    foreach ($r in $rows) { $n += $r.$field }
    return $n
}

$totalLogical = Get-Sum $fileRows 'Logical'
$totalUnsafe = Get-Sum $fileRows 'UnsafeLines'
$totalUnv = Get-Sum $fileRows 'UnverifiedLines'
$totalCoverage = if ($totalLogical -gt 0) { 1.0 - ($totalUnsafe / $totalLogical) } else { 0.0 }

$stdRows = @($fileRows | Where-Object { $_.File -like 'std/*' })
$shRows = @($fileRows | Where-Object { $_.File -notlike 'std/*' })
$stdBlocks = Get-Sum $stdRows 'Blocks'
$shBlocks = Get-Sum $shRows 'Blocks'
$stdLogical = Get-Sum $stdRows 'Logical'
$shLogical = Get-Sum $shRows 'Logical'
$stdUnsafe = Get-Sum $stdRows 'UnsafeLines'
$shUnsafe = Get-Sum $shRows 'UnsafeLines'
$stdCoverage = if ($stdLogical -gt 0) { 1.0 - ($stdUnsafe / $stdLogical) } else { 0.0 }
$shCoverage = if ($shLogical -gt 0) { 1.0 - ($shUnsafe / $shLogical) } else { 0.0 }

# --- output -----------------------------------------------------------------
if ($Json) {
    $report = [ordered]@{
        root                     = $Root
        files                    = $files.Count
        logical_lines            = $totalLogical
        unsafe_blocks            = $totalBlocks
        unsafe_blocks_with_reason = $reasoned
        unsafe_blocks_selfhost   = $shBlocks
        unsafe_blocks_std        = $stdBlocks
        unsafe_lines             = $totalUnsafe
        unverified_lines         = $totalUnv
        coverage                 = [Math]::Round($totalCoverage, 4)
        by_class                 = $byClass
        files_breakdown          = @($fileRows | Sort-Object -Property Blocks -Descending | ForEach-Object {
            [ordered]@{ file = $_.File; blocks = $_.Blocks; logical = $_.Logical; coverage = [Math]::Round($_.Coverage, 4) }
        })
    }
    $report | ConvertTo-Json -Depth 5
    exit 0
}

Write-Output "O0 - Zeus baseline (static, no driver, no build)"
Write-Output ("root={0}  files={1}  logical_lines={2}" -f $Root, $files.Count, $totalLogical)
Write-Output ""
Write-Output ("unsafe blocks: {0}  (selfhost={1}, std={2})" -f $totalBlocks, $shBlocks, $stdBlocks)
Write-Output ("  with // O<n>: reason: {0}/{1}  (law L4'; baseline expected 0)" -f $reasoned, $totalBlocks)
Write-Output "  by reason class - blocks tainted / sites (calls):"
foreach ($k in $NCLASS) {
    Write-Output ("    {0}  {1,-28} {2,6} blocks / {3,6} sites" -f $k.Id, $k.Why, $byClass[$k.Id], $sites[$k.Id])
}
Write-Output ""
Write-Output ("unsafe-free line coverage: {0:P2}  (logical={1}, unsafe_lines={2}, unverified_lines={3})" -f $totalCoverage, $totalLogical, $totalUnsafe, $totalUnv)
Write-Output ""
Write-Output "std/ split (law L11 - never exempt):"
Write-Output ("  std      files={0} blocks={1} logical={2} coverage={3:P2}" -f $stdRows.Count, $stdBlocks, $stdLogical, $stdCoverage)
Write-Output ("  selfhost files={0} blocks={1} logical={2} coverage={3:P2}" -f $shRows.Count, $shBlocks, $shLogical, $shCoverage)

Write-Output ""
Write-Output "negative corpus (selfhost/corpus/negative, frozen when O0 closes):"
Write-Output ("  listed={0}  on_disk={1}  accepted={2}  rejected={3}  rejected-wrong={4}  unknown={5}" -f $neg.listed, $neg.onDisk, $neg.accepted, $neg.rejected, $neg.wrong, $neg.unknown)
if ($neg.listed -gt 0) {
    Write-Output ("  R-false-accept = {0}/{1} = {2:P1}  (programs that MUST be refused, and are not)" -f $neg.accepted, $neg.listed, ($neg.accepted / $neg.listed))
}
if ($neg.problems.Count -gt 0) {
    Write-Output "  PROBLEMS:"
    foreach ($p in $neg.problems) { Write-Output ("    - " + $p) }
}

if ($Explain -or $Split -or ($Top -gt 0)) {
    $sorted = @($fileRows | Sort-Object -Property Blocks -Descending)
    if ($Top -gt 0) { $sorted = @($sorted | Select-Object -First $Top) }
    else { $sorted = @($sorted | Where-Object { $_.Blocks -gt 0 }) }
    Write-Output ""
    Write-Output "per-file (sorted by unsafe blocks):"
    Write-Output ("{0,6}  {1,8}  {2,7}  {3}" -f "blocks", "logical", "cover", "file")
    foreach ($r in $sorted) {
        Write-Output ("{0,6}  {1,8}  {2,7:P1}  {3}" -f $r.Blocks, $r.Logical, $r.Coverage, $r.File)
    }
    if ($Top -eq 0) {
        $biggest = @($allBlocks | Sort-Object -Property Size -Descending | Select-Object -First 5)
        Write-Output ""
        Write-Output "five largest blocks (candidates for O1 first, not for O5):"
        foreach ($b in $biggest) {
            Write-Output ("  {0,5} lines  {1}:{2}-{3}  [{4}]" -f $b.Size, $b.File, $b.Line, $b.EndLine, $b.Classes)
        }
    }
}

if ($Check) {
    # The block total is 1734, not the 1737 the hand count gave: three
    # `unsafe {` occurrences in parser.vyn are inside comments and a string
    # (parser.vyn:60, :3490, :3520), so a raw regex counts them and a lexer
    # does not.  The lexed number is the correct one.
    #
    # O1 rebaseline (2026-12-19): std gained std/arena.vyn and its alloc/vector/
    # string/hash_map/hash_set migrations, so the counts moved from
    # blocks=1734, std=61, selfhost=1673 to 1735 / 68 / 1667.
    #
    # O2 rebaseline (2026-12-19): mir_builder.vyn added the borrow-counter
    # accounting snapshot/trace under --audit-unsafe (8 new `unsafe` blocks),
    # so the counts moved from 1735 / 68 / 1667 to 1743 / 68 / 1675.
    #
    # O3 rebaseline (2026-12-19): the pure-B1 `unsafe` blocks in selfhost/ were
    # renamed to `unverified` (no new `unsafe` block was added), so the counts
    # moved from 1743 / 68 / 1675 to 1723 / 68 / 1655.
    #
    # O5 rebaseline (2026-12-20): mir_builder.vyn added the NLL-lite/reborrow
    # side tables and their unsafe pool accessors (selfhost 1655 -> 1718, +63),
    # and std/ gained the const T& counterparts (cget/cref/at/find_slot etc.:
    # std 68 -> 76, +8).  The lexed count is blocks=1794, std=76,
    # selfhost=1718.  (O4's 1740 was within 2% of 1723 and was not rebaselined.)
    #
    # O5-D3 rebaseline (2026-12-20): const-method overloading (`parser.vyn`
    # side-table, `module_io.vyn` #c marker, `hir_builder.vyn` receiver rank
    # and const body selection, `mir_builder.vyn` receiver lifetime, plus
    # `emitter.vyn` ABV mangle) added 7 `unsafe` blocks in selfhost/
    # (1718 -> 1725); std/ unchanged (76).  The lexed count is blocks=1801,
    # std=76, selfhost=1725; coverage stays 56.33% (not below the O5 baseline).
    # O6a rebaseline (2026-12-22): the MSVC vtable/RTTI/comdat/thunk emitter
    # in `emitter.vyn` and the virtual-call lowering added unsafe blocks for
    # raw MIR/vtable record access (selfhost 1725 -> 1844, +119; std unchanged
    # at 76).  The outer wrappers were narrowed so line coverage stays above
    # the O6a baseline (56.64% >= 56.57%): logical=43831, unsafe_lines=19004,
    # unverified_lines=1017.  Lexed count: blocks=1920, std=76, selfhost=1844.
    # O6b-M3 rebaseline (2026-12-23): the Itanium mangler, LP64 polymorphic
    # layout, vtable/RTTI/thunk/D0 emitter in `emitter.vyn`, the harness
    # layout branch in `hir_builder.vyn` and the field-pool fix in
    # `mir_builder.vyn` added unsafe blocks for raw MIR/char/vtable record
    # access (selfhost 1844 -> 1959, +115; std unchanged at 76).  Coverage
    # rises (57.56% >= 56.79%): logical=47824, unsafe_lines=20295,
    # unverified_lines=1063.  Lexed count: blocks=2035, std=76, selfhost=1959.
    # 0.7.2 rebaseline (2026-12-28): P1 (LLVM O2 pipeline + vararg
    # promotions in `emitter.vyn`) and I11 (source-level C++ ABI: standard
    # mangling, `extern "C++"`, Win64 aggregate ABI, vtable/RTTI binding in
    # `emitter.vyn`, `hir_builder.vyn`, `mir_builder.vyn`, `parser.vyn`,
    # `module_io.vyn`) added unsafe blocks for raw MIR/type/vtable record
    # access (selfhost 1959 -> 2014, +55; std unchanged at 76).  Coverage
    # rises (57.86% >= 56.57%): logical=49749, unsafe_lines=20962,
    # unverified_lines=1072.  Lexed count: blocks=2090, std=76, selfhost=2014.
    # 0.7.4 rebaseline (2026-12-28): I8 provenance side-tables and summary
    # callee in `hir_builder.vyn` added unsafe blocks for raw side-table /
    # HIR pool access (selfhost 2014 -> 2074, +60; std unchanged at 76).
    # Coverage rises (58.00% >= 57.86%): logical=50648, unsafe_lines=21270,
    # unverified_lines=1072.  Lexed count: blocks=2150, std=76, selfhost=2074.
    # 0.7.5 rebaseline (2026-12-28): I9 borrow graph side-tables in
    # `mir_builder.vyn` replaced counter reads in the unsafe borrow checks
    # (selfhost 2074 -> 2071, -3; std unchanged at 76).  Coverage rises
    # (58.01% >= 58.00%): logical=50735, unsafe_lines=21302,
    # unverified_lines=1072.  Lexed count: blocks=2147, std=76, selfhost=2071.
    # 0.7.5 I10 (2026-12-28): C2 closed in `emitter.vyn` (removed the
    # `cur_in_unsafe_` guard in `emit_bounds_check` and three assignments;
    # no unsafe block changed).  logical=50725 (-10), unsafe_lines=21302,
    # unverified_lines=1072, coverage 58.00% >= 57.86%.  Lexed count unchanged:
    # blocks=2147, std=76, selfhost=2071.
    # 0.7.5 I7 (2026-12-29): `unverified fn` desugaring in `parser.vyn`
    # (`wrap_unverified_body`/`wrap_fn_body_unverified`; the helper reads
    # and rewrites `fpool_[idx]` through two new `unsafe` blocks, selfhost
    # 2071 -> 2073, +2; std unchanged at 76).  logical=50805 (+80),
    # unsafe_lines=21334 (+32), unverified_lines=1072, coverage
    # 58.01% >= 57.86%.  Lexed count: blocks=2149, std=76, selfhost=2073.
    # 0.7.5 Z2.1/Z2.2 rebaseline (2026-12-29): the lifetime/borrow checks from
    # the independent Z2 audit fix rounds (`mir_builder.vyn` lifetime and
    # borrow helpers, `hir_builder.vyn` user-defined `move` test) added
    # unsafe blocks for raw expression/type record access (selfhost 2073 ->
    # 2131, +58; std unchanged at 76).  Coverage rises (58.16% >= 58.01%):
    # logical=51580, unsafe_lines=21582, unverified_lines=1072.  Lexed count:
    # blocks=2207, std=76, selfhost=2131.
    # 0.7.5 Z2.3 rebaseline (2026-12-29): const/rvalue reference binding checks
    # from the independent Z2 audit fix rounds added unsafe blocks for raw
    # expression/type/parameter record access in `mir_builder.vyn` (selfhost
    # 2131 -> 2138, +7; std unchanged at 76).  Coverage rises (58.23% >=
    # 58.16%): logical=51759, unsafe_lines=21619, unverified_lines=1072.
    # 0.7.5 Z2.5 rebaseline (2026-12-30): second-round audit fixes added
    # unsafe blocks for raw expression/instruction record access in
    # `mir_builder.vyn` (`ptr_origin_root_l`, `expr_const_l`,
    # `place_root_var_core`, `place_contains_l`) and `hir_builder.vyn`
    # (`hir_expr_const`) (selfhost 2138 -> 2148, +10; std unchanged at 76).
    # Coverage rises (58.30% >= 58.23%): logical=51940, unsafe_lines=21659,
    # unverified_lines=1072.
    # Lexed count: blocks=2224, std=76, selfhost=2148.
    # 0.7.5 Z2.5 review round 3 (2026-12-30): the probe/alias/lifetime follow-up
    # fixes from the Z2.5 review added unsafe blocks for raw expression record
    # access in `mir_builder.vyn` (`ptr_origin_root_l` ternary/depth,
    # `place_is_ptr_deref_l`, `place_root_var_core`, `check_call_alias_l`,
    # `ex_call` receiver unwrap, `st_decl` strict pointer deref bind) and
    # `hir_builder.vyn` (`hir_expr_const` pointer-base stop) (selfhost 2148 ->
    # 2157, +9; std unchanged at 76).  Coverage rises (58.33% >= 58.30%):
    # logical=52059, unsafe_lines=21692, unverified_lines=1072.
    # Lexed count: blocks=2233, std=76, selfhost=2157.
    # 0.7.5 Z2.7 rebaseline (2026-12-30): third-round audit fixes added unsafe
    # blocks for raw expression/type record access in `mir_builder.vyn`
    # (multi-origin union + normalized place-path overlap helpers, const-l
    # depth/loops, call-alias receiver pointee origins) and `hir_builder.vyn`
    # (deep const-cast/ternary walk) (selfhost 2157 -> 2183, +26; std unchanged
    # at 76).  Coverage rises (58.41% >= 58.33%): logical=52431,
    # unsafe_lines=21806, unverified_lines=1072.
    # Lexed count: blocks=2259, std=76, selfhost=2183.
    # 0.7.5 Z2.8 rebaseline (2026-12-30): fourth-round audit fixes added unsafe
    # blocks for raw expression/type/instruction record access in
    # `mir_builder.vyn` (canonical pointer roots, normalized place-path overlap
    # with canonical roots, iterative const/ptr walks, origin base offsets,
    # ternary overlap, receiver pair skip) and `hir_builder.vyn` (iterative
    # ptr/expr const walk) (selfhost 2183 -> 2207, +24; std unchanged at 76).
    # Coverage rises (58.51% >= 58.41%): logical=52703, unsafe_lines=21869,
    # unverified_lines=1072.
    # Lexed count: blocks=2283, std=76, selfhost=2207.
    $expected = @{ blocks = 2283; std = 76; sh = 2207 }
    $bad = @()
    if ([Math]::Abs($totalBlocks - $expected.blocks) -gt ($expected.blocks * 0.02)) {
        $bad += "blocks=$totalBlocks / want $($expected.blocks) +-2%"
    }
    if ([Math]::Abs($stdBlocks - $expected.std) -gt ($expected.std * 0.02)) {
        $bad += "std=$stdBlocks / want $($expected.std) +-2%"
    }
    if ([Math]::Abs($shBlocks - $expected.sh) -gt ($expected.sh * 0.02)) {
        $bad += "selfhost=$shBlocks / want $($expected.sh) +-2%"
    }
    if ($bad.Count -gt 0) {
        Write-Output ""
        Write-Output ("CHECK FAILED: " + ($bad -join "; "))
        exit 1
    }
    if ($neg.problems.Count -gt 0) {
        Write-Output ""
        Write-Output ("CHECK FAILED: negative corpus has " + $neg.problems.Count + " problem(s)")
        exit 1
    }
    Write-Output ""
    Write-Output "CHECK OK: block counts within 2% of the lexed baseline, negative corpus consistent"
}
exit 0
