# selfhost/z2_audit.ps1 - Z2: memory-safety audit.
#
# Runs a built self-hosted driver over the parser-free fixtures in
# selfhost/z2/ listed in selfhost/z2/manifest.txt (6 TAB-separated columns:
# id, file, mode, expect, expect_detail, note) and checks every row:
#
#   ok   exit 0 and every ';;'-separated regex in expect_detail matches
#        the driver output (empty detail = just exit 0); mode c also
#        requires a non-empty object file to be written;
#   err  exit != 0, every diagnostic line 'file:line:col: error: msg' refers
#        to the row's fixture file and matches exactly one expected
#        'line:col:regex' (and every expectation is matched by some error
#        line); a warning fails, and so does a non-diagnostic line that looks
#        like error/crash text (c mode: any non-diagnostic line; hir/mir/llvm
#        dumps printed before the error are allowed); mode c also requires
#        that no object file was written;
#   gap  a known gap queued for Y1: only the recorded 'exit=N' is checked;
#        a changed exit code fails the audit so the manifest can be updated.
#
# Duplicate ids and duplicate (file, mode) pairs fail before any driver run.
# expect_detail is split on ';;' (not '||') so regexes can alternate with '|'.
#
# The .vyn files themselves must not be valid fixtures for the golden corpus:
# they live here (not in selfhost/corpus/) so golden counts stay untouched.
#
# Usage (from the repository root):
#   pwsh -NoProfile -File selfhost/z2_audit.ps1 -Driver <stage1>\vyn_selfhost.exe
#   pwsh -NoProfile -File selfhost/z2_audit.ps1 -Driver ... -VymDir <std-vym>

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$Root = "",
    [string]$VymDir = ""
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $Driver -PathType Leaf)) {
    Write-Output ("FAILED: driver not found: " + $Driver)
    exit 1
}
$driverPath = (Resolve-Path -LiteralPath $Driver).Path
if ($Root -ne "") {
    if (-not (Test-Path -LiteralPath $Root -PathType Container)) {
        Write-Output ("FAILED: root not found: " + $Root)
        exit 1
    }
    $repo = (Resolve-Path -LiteralPath $Root).Path
} else {
    $repo = Split-Path $PSScriptRoot -Parent
}
Set-Location $repo

$z2Dir = "selfhost/z2"
$manifestPath = [System.IO.Path]::Combine($repo, "selfhost", "z2", "manifest.txt")
if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
    Write-Output ("FAILED: manifest not found: " + $manifestPath)
    exit 1
}

if ($VymDir -eq "") {
    $driverDir = Split-Path $driverPath -Parent
    $runDir = Split-Path $driverDir -Parent
    $cands = @(
        [System.IO.Path]::Combine($runDir, "std-vym"),
        [System.IO.Path]::Combine($driverDir, "std-vym")
    )
    foreach ($c in $cands) {
        if (Test-Path -LiteralPath $c -PathType Container) { $VymDir = $c; break }
    }
}
if ($VymDir -eq "" -or -not (Test-Path -LiteralPath $VymDir -PathType Container)) {
    Write-Output ("FAILED: std-vym directory not found next to the driver; pass -VymDir <dir>")
    exit 1
}
$vymPath = (Resolve-Path -LiteralPath $VymDir).Path

$tmpBase = [System.IO.Path]::Combine([System.IO.Path]::GetTempPath(), "vyn_z2")
if (Test-Path -LiteralPath "D:\AppData\Local\Temp\opencode" -PathType Container) {
    $tmpBase = [System.IO.Path]::Combine("D:\AppData\Local\Temp\opencode", "vyn_z2")
}
New-Item -ItemType Directory -Force -Path $tmpBase | Out-Null

function Strip-Ansi([string]$s) {
    return [regex]::Replace($s, "\x1b\[[0-9;]*m", "")
}

function Invoke-Driver([string[]]$extra) {
    $argv = @($extra)
    $tag = [System.Guid]::NewGuid().ToString("N")
    $outTmp = [System.IO.Path]::Combine($tmpBase, "out_" + $tag + ".txt")
    $errTmp = [System.IO.Path]::Combine($tmpBase, "err_" + $tag + ".txt")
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
    return @{ Exit = $rc; Lines = @($outLines + $errLines) }
}

$entries = New-Object System.Collections.Generic.List[hashtable]
$lineNo = 0
foreach ($line in [System.IO.File]::ReadAllLines($manifestPath)) {
    $lineNo++
    if ($line.Trim() -eq "" -or $line.StartsWith("#")) { continue }
    $cols = $line -split ([string][char]9)
    if ($cols.Count -ne 6) {
        Write-Output ("FAILED: manifest line " + $lineNo + ": expected 6 TAB-separated columns, got " + $cols.Count)
        exit 1
    }
    $entries.Add(@{ Id = $cols[0]; File = $cols[1]; Mode = $cols[2]; Expect = $cols[3]; Detail = $cols[4]; Note = $cols[5] })
}

$listed = @{}
$seenIds = @{}
$seenFileModes = @{}
foreach ($e in $entries) {
    if ($e.Mode -notin @("hir", "mir", "llvm", "c")) {
        Write-Output ("FAILED: " + $e.Id + ": unknown mode '" + $e.Mode + "'")
        exit 1
    }
    if ($e.Expect -notin @("ok", "err", "gap")) {
        Write-Output ("FAILED: " + $e.Id + ": unknown expect '" + $e.Expect + "'")
        exit 1
    }
    if ($seenIds.ContainsKey($e.Id)) {
        Write-Output ("FAILED: duplicate id '" + $e.Id + "'")
        exit 1
    }
    $seenIds[$e.Id] = $true
    $fmKey = ($e.File -replace "\\", "/") + "|" + $e.Mode
    if ($seenFileModes.ContainsKey($fmKey)) {
        Write-Output ("FAILED: duplicate (file, mode) for " + $e.Id + ": " + $e.File + " [" + $e.Mode + "]")
        exit 1
    }
    $seenFileModes[$fmKey] = $true
    if (-not (Test-Path -LiteralPath $e.File -PathType Leaf)) {
        Write-Output ("FAILED: " + $e.Id + ": fixture not found: " + $e.File)
        exit 1
    }
    $listed[$e.File] = $true
}
$z2Files = Get-ChildItem -LiteralPath (Join-Path $repo $z2Dir) -Filter "*.vyn" -File
foreach ($f in $z2Files) {
    $rel = $z2Dir + "/" + $f.Name
    if (-not $listed.ContainsKey($rel)) {
        Write-Output ("FAILED: fixture not listed in manifest: " + $rel)
        exit 1
    }
}

$pass = 0
$fail = 0
$gap = 0
$failLines = New-Object System.Collections.Generic.List[string]
$gapLines = New-Object System.Collections.Generic.List[string]

foreach ($e in $entries) {
    $rel = $e.File
    $inc = @("-I", $z2Dir, "-I", $vymPath)
    $objPath = ""
    switch ($e.Mode) {
        "hir"  { $argv = @("--hir", $rel) + $inc }
        "mir"  { $argv = @("--mir", $rel) + $inc }
        "llvm" { $argv = @("--llvm", $rel) + $inc }
        "c"    {
            $objPath = [System.IO.Path]::Combine($tmpBase, ([System.Guid]::NewGuid().ToString("N")) + ".obj")
            $argv = @($rel) + $inc + @("-c", "-o", $objPath)
        }
    }
    $res = Invoke-Driver $argv
    $objExists = $false
    $objSize = [long]0
    if ($objPath -ne "") {
        if (Test-Path -LiteralPath $objPath -PathType Leaf) {
            $objExists = $true
            $objSize = (Get-Item -LiteralPath $objPath).Length
        }
        Remove-Item -LiteralPath $objPath -Force -ErrorAction SilentlyContinue
    }

    if ($e.Expect -eq "gap") {
        $expExit = -1
        if ($e.Detail -match "^exit=(\d+)$") { $expExit = [int]$Matches[1] }
        if ($expExit -lt 0) {
            $fail++
            $failLines.Add("FAIL " + $e.Id + ": malformed gap detail '" + $e.Detail + "'")
        } elseif ($res.Exit -ne $expExit) {
            $fail++
            $failLines.Add("FAIL " + $e.Id + " (" + $rel + " " + $e.Mode + "): gap exit changed: expected exit=" + $expExit + ", got " + $res.Exit + " - update manifest (" + $e.Note + ")")
        } else {
            $gap++
            $gapLines.Add("GAP  " + $e.Id + " (exit=" + $res.Exit + "): " + $e.Note)
        }
        continue
    }

    if ($e.Expect -eq "ok") {
        $ok = ($res.Exit -eq 0)
        $why = ""
        if (-not $ok) {
            $why = "exit=" + $res.Exit + ", expected 0"
        } elseif ($e.Mode -eq "c" -and -not $objExists) {
            $ok = $false
            $why = "no object file produced"
        } elseif ($e.Mode -eq "c" -and $objSize -le 0) {
            $ok = $false
            $why = "empty object file"
        } else {
            $all = ($res.Lines -join ([string][char]10))
            foreach ($rx in ($e.Detail -split ";;")) {
                if ($rx.Trim() -eq "") { continue }
                if (-not [regex]::IsMatch($all, $rx)) {
                    $ok = $false
                    $why = "output does not match /" + $rx + "/"
                    break
                }
            }
        }
        if ($ok) { $pass++ } else {
            $fail++
            $failLines.Add("FAIL " + $e.Id + " (" + $rel + " " + $e.Mode + "): " + $why)
        }
        continue
    }

    # expect = err
    $diagRx = "^(?<file>.*):(?<line>\d+):(?<col>\d+): (?<sev>error|warning): (?<msg>.*)$"
    $suspiciousRx = "(?i)\berror\b|\bwarning\b|\bpanic(ed|ked)?\b|\bassertion\b|\bassert\b|\bfatal\b|\bsegmentation\b|\bcrash(ed)?\b|\bexception\b|\babort(ed)?\b|\bunhandled\b|LLVM ERROR"
    $relNorm = ($rel -replace "\\", "/")
    while ($relNorm.StartsWith("./")) { $relNorm = $relNorm.Substring(2) }
    $relFull = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($repo, $rel))
    $errs = New-Object System.Collections.Generic.List[hashtable]
    $warns = New-Object System.Collections.Generic.List[string]
    $stray = New-Object System.Collections.Generic.List[string]
    foreach ($l in $res.Lines) {
        $t = $l.Trim()
        if ($t -eq "") { continue }
        $m = [regex]::Match($t, $diagRx)
        if (-not $m.Success) {
            if ($e.Mode -eq "c" -or $t -match $suspiciousRx) { $stray.Add($t) }
            continue
        }
        if ($m.Groups["sev"].Value -eq "warning") { $warns.Add($t); continue }
        $df = $m.Groups["file"].Value
        $dfNorm = ($df -replace "\\", "/")
        while ($dfNorm.StartsWith("./")) { $dfNorm = $dfNorm.Substring(2) }
        $fileOk = ($dfNorm -ieq $relNorm)
        if (-not $fileOk) {
            try {
                if ([System.IO.Path]::GetFullPath($df) -ieq $relFull) { $fileOk = $true }
            } catch { }
        }
        $errs.Add(@{
            File   = $df
            FileOk = $fileOk
            Line   = [int]$m.Groups["line"].Value
            Col    = [int]$m.Groups["col"].Value
            Msg    = $m.Groups["msg"].Value
            Used   = $false
        })
    }
    $exp = New-Object System.Collections.Generic.List[hashtable]
    foreach ($part in ($e.Detail -split ";;")) {
        if ($part.Trim() -eq "") { continue }
        $pm = [regex]::Match($part, "^(?<line>\d+):(?<col>\d+):(?<rx>.*)$")
        if (-not $pm.Success) {
            Write-Output ("FAILED: " + $e.Id + ": malformed err entry '" + $part + "'")
            exit 1
        }
        $exp.Add(@{ Line = [int]$pm.Groups["line"].Value; Col = [int]$pm.Groups["col"].Value; Rx = $pm.Groups["rx"].Value; Used = $false })
    }
    $ok = $true
    $why = ""
    if ($res.Exit -eq 0) {
        $ok = $false
        $why = "exit=0, expected a diagnostic error (compiler accepted the fixture)"
    } elseif ($errs.Count -eq 0) {
        $ok = $false
        $why = "exit=" + $res.Exit + " without a diagnostic error line"
    } elseif ($exp.Count -eq 0) {
        $ok = $false
        $why = "no expectations in manifest"
    } elseif ($warns.Count -gt 0) {
        $ok = $false
        $why = "unexpected warning: " + $warns[0]
    } elseif ($stray.Count -gt 0) {
        $ok = $false
        $why = "unexpected non-diagnostic output line: " + $stray[0]
    }
    if ($ok) {
        foreach ($d in $errs) {
            if (-not $d.FileOk) {
                $ok = $false
                $why = "error points at another file: " + $d.File + ":" + $d.Line + ":" + $d.Col
                break
            }
        }
    }
    if ($ok) {
        foreach ($x in $exp) {
            $hit = $false
            foreach ($d in $errs) {
                if ($d.Used) { continue }
                if ($d.Line -eq $x.Line -and $d.Col -eq $x.Col -and [regex]::IsMatch($d.Msg, $x.Rx)) {
                    $d.Used = $true
                    $x.Used = $true
                    $hit = $true
                    break
                }
            }
            if (-not $hit) {
                $ok = $false
                $why = "no error line matches " + $x.Line + ":" + $x.Col + ": /" + $x.Rx + "/"
                break
            }
        }
    }
    if ($ok) {
        foreach ($d in $errs) {
            if (-not $d.Used) {
                $ok = $false
                $why = "unexpected error " + $d.Line + ":" + $d.Col + ": " + $d.Msg
                break
            }
        }
    }
    if ($ok -and $e.Mode -eq "c" -and $objExists) {
        $ok = $false
        $why = "object file written despite error"
    }
    if ($ok) { $pass++ } else {
        $fail++
        $failLines.Add("FAIL " + $e.Id + " (" + $rel + " " + $e.Mode + "): " + $why)
    }
}

foreach ($g in $gapLines) { Write-Output $g }
foreach ($f in $failLines) { Write-Output $f }
Write-Output ("Z2 audit: " + $entries.Count + " rows, " + $pass + " pass, " + $fail + " fail, " + $gap + " gap (known Y1)")
if ($fail -gt 0) { exit 1 }
exit 0
