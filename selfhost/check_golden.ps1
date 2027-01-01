# selfhost/check_golden.ps1 - H9.3: the oracle-free parity gate.
#
# Compares a built `vyn_selfhost.exe` against the frozen baseline in
# `selfhost/golden/<platform>` (see `selfhost/freeze_golden.ps1`); the manifest
# carries `platform=win64|linux` and the gate only accepts the tree whose
# platform matches the host.  No C++ compiler and
# no oracle binary is run or required here: this is the gate that still works
# after the C++ tree was deleted (H9.9).
#
# Sections (all enabled by default, -Modes limits them):
#
#   lex, tokens, ast, hir, mir, llvm   dump text + exit status, every fixture
#   c                                  -c object/.vym SHA-256 + merged output + exit
#   o                                  -o *.i file SHA-256 + merged output + exit
#   run                                --run raw stdout/stderr + exit (interp corpus)
#   link                               link stderr (<OUT>/<RT> normalized) + the
#                                      linked executable's raw stdout/stderr/exit
#                                      and every file it writes
#
# `golden/exceptions.txt` lists the records whose *oracle* run crashed (there is
# no reference output).  The gate skips the byte comparison for those records but
# still fails if the port also crashes on them.
#
# Usage (from the repository root):
#   powershell -NoProfile -File selfhost/check_golden.ps1 -Driver <path>\vyn_selfhost.exe
#   powershell -NoProfile -File selfhost/check_golden.ps1 -Driver ... -Modes lex,ast
#   powershell -NoProfile -File selfhost/check_golden.ps1 -Driver ... -Filter 01_*
#   powershell -NoProfile -File selfhost/check_golden.ps1 -Driver ... -Golden C:\scratch\golden
#   ... -Parallel 1          # run fixtures serially (1..5, default 5)
#
# Fixtures run through a pool of at most 5 workers (an 8 GB machine limit).
# Every job gets its own output directory and TEMP/TMP, so concurrent
# compiler/linker runs cannot collide on scratch `.ll` files or outputs.
#
# Exit 0 iff every selected check matches the frozen baseline.

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$Golden = "selfhost/golden",
    [string]$TempRoot = "",
    # Runtime object the driver links with.  Defaults to $env:VYNRT_LIB_PATH,
    # then `build\rt.obj`.  Its path is normalised to `<RT>` in the `link`
    # diagnostics so the baseline does not depend on where the object lives.
    [string]$Runtime = "",
    # Linker the driver uses.  Defaults to $env:VYN_LINKER, then the first
    # `clang++` on PATH; its path is normalised to `<CLANG>` (same rule as
    # freeze_golden.ps1).
    [string]$Linker = "",
    # Directory holding the prebuilt `.vym` module interfaces the corpus
    # imports (`math`, `unique_ptr`, `vector`).  It is appended to the fixture's
    # own `-I`, so the gate no longer depends on whatever `std/*.vym` a working
    # tree happens to contain (a fresh checkout has none) while the resolved
    # interface bytes stay the same as when the baseline was frozen.
    [string]$VymDir = "",
    [int]$TimeoutSec = 120,
    [string]$Modes = "lex,tokens,ast,hir,mir,llvm,c,o,run,link",
    [string]$Filter = "",
    # How many mismatches to describe per section.
    [int]$MaxReport = 10,
    # Fixtures run concurrently.  Default and maximum are 5: each worker
    # spawns the compiler/linker, so more does not fit an 8 GB machine.
    [int]$Parallel = 5
)

$ErrorActionPreference = "Stop"

if ($Parallel -lt 1 -or $Parallel -gt 5) {
    Write-Output "FAILED: -Parallel must be between 1 and 5 (default 5; 8 GB RAM limit)"
    exit 1
}

function Fail([string]$msg) {
    Write-Output ("FAILED: " + $msg)
    exit 1
}

$repo = Split-Path $PSScriptRoot -Parent
Set-Location $repo

if (-not (Test-Path -LiteralPath $Driver)) { Fail ("driver not found: " + $Driver) }
$driverPath = (Resolve-Path -LiteralPath $Driver).Path

$hostPlatform = "unknown"
if ($env:OS -eq "Windows_NT") { $hostPlatform = "win64" }
elseif ($IsLinux) { $hostPlatform = "linux" }

$goldenRoot = $Golden
if (-not [System.IO.Path]::IsPathRooted($goldenRoot)) { $goldenRoot = Join-Path $repo $goldenRoot }
if (-not (Test-Path -LiteralPath $goldenRoot)) { Fail ("golden tree not found: " + $goldenRoot) }
# Hecate: the golden root holds one complete tree per platform (win64/ and,
# later, linux/).  An explicit tree with its own manifest.txt is also accepted,
# but its `platform=` key must match the host so the two baselines cannot
# overwrite or compare against each other.
$goldenDir = $goldenRoot
if (-not (Test-Path -LiteralPath (Join-Path $goldenDir "manifest.txt"))) {
    $goldenDir = Join-Path $goldenRoot $hostPlatform
}

$manifestPath = Join-Path $goldenDir "manifest.txt"
if (-not (Test-Path -LiteralPath $manifestPath)) {
    Fail ("no golden tree for host platform '" + $hostPlatform + "': " + $manifestPath)
}
$manifest = @{}
foreach ($line in (Get-Content -LiteralPath $manifestPath)) {
    $eq = $line.IndexOf("=")
    if ($eq -gt 0) { $manifest[$line.Substring(0, $eq)] = $line.Substring($eq + 1) }
}
if ($manifest["format"] -ne "1") { Fail ("unsupported golden format: " + $manifest["format"]) }
if (-not $manifest.ContainsKey("platform")) {
    Fail ("golden manifest has no platform= key: " + $manifestPath)
}
if ($manifest["platform"] -ne $hostPlatform) {
    Fail ("golden platform mismatch: tree is '" + $manifest["platform"] +
          "', host is '" + $hostPlatform + "' (" + $goldenDir + ")")
}

$corpusPath = Join-Path $goldenDir "corpus.txt"
if (-not (Test-Path -LiteralPath $corpusPath)) { Fail "corpus.txt missing from the golden tree" }
$all = @(Get-Content -LiteralPath $corpusPath | Where-Object { $_ -ne "" })
if ($Filter -ne "") { $all = @($all | Where-Object { (Split-Path $_ -Leaf) -like $Filter }) }
if ($all.Count -eq 0) { Fail "no fixtures matched" }

$modeSet = @{}
foreach ($m in $Modes.Split(",")) { $k = $m.Trim(); if ($k -ne "") { $modeSet[$k] = $true } }

# Records whose *oracle* run crashed have no reference output (freeze_golden.ps1
# writes exceptions.txt).  The gate skips the byte comparison for those but still
# requires that the self-host compiler handles the input without crashing.
$script:Exceptions = @{}
$exceptionsPath = Join-Path $goldenDir "exceptions.txt"
if (Test-Path -LiteralPath $exceptionsPath) {
    foreach ($line in (Get-Content -LiteralPath $exceptionsPath)) {
        $t = $line.Trim()
        if ($t -eq "" -or $t.StartsWith("#")) { continue }
        $f = $t.Split("|")
        if ($f.Count -ge 2) { $script:Exceptions[$f[0] + "|" + $f[1]] = $t }
    }
}

# The link section needs the runtime object.  The oracle has its archive path
# baked in; the self-host driver reads VYNRT_LIB_PATH (H9.1).  `-Runtime` wins,
# then the caller's environment, then the historical `build\rt.obj` (the path
# the baseline was frozen with, and the only one that exists while `src/**` is
# still around).
$defaultRt = Join-Path $repo "build\rt.obj"
$rtUsed = $Runtime
if (-not $rtUsed) { $rtUsed = $env:VYNRT_LIB_PATH }
if (-not $rtUsed -and (Test-Path -LiteralPath $defaultRt)) { $rtUsed = $defaultRt }
if ($rtUsed) { $env:VYNRT_LIB_PATH = $rtUsed }
if ($manifest["runtime_sha256"] -ne "-" -and $rtUsed -and
    (Test-Path -LiteralPath $rtUsed)) {
    $rtSha = (Get-FileHash -LiteralPath $rtUsed -Algorithm SHA256).Hash
    if ($rtSha -ne $manifest["runtime_sha256"]) {
        Write-Output ("warning: runtime differs from the frozen one (" + $rtSha + " vs " +
                      $manifest["runtime_sha256"] + "): " + $rtUsed)
    }
}

# --- helpers -------------------------------------------------------------------
$script:Latin1 = [System.Text.Encoding]::GetEncoding(28591)

$script:RtPaths = @(
    (Join-Path $repo "build\Release\vynrt.lib"),
    ((Join-Path $repo "build\Release\vynrt.lib") -replace '\\', '/'),
    (Join-Path $repo "build\rt.obj"),
    ((Join-Path $repo "build\rt.obj") -replace '\\', '/')
)
# H9.5: an Vyn-only bootstrap links with `rt.obj` in a per-run temp directory,
# so normalise whatever runtime the driver actually uses to `<RT>` as well.
if ($rtUsed) {
    $script:RtPaths += $rtUsed
    $script:RtPaths += ($rtUsed -replace '\\', '/')
}

# H9.6: the linker path appears in the `linker failed (exit code ...)`
# diagnostics.  Fold both spellings to `<CLANG>` (same rule as
# freeze_golden.ps1) so the baseline does not depend on where LLVM is
# installed.  `-Linker` wins, then VYN_LINKER, then the first `clang++` on PATH.
$linkerPath = $Linker
if (-not $linkerPath) { $linkerPath = $env:VYN_LINKER }
if (-not $linkerPath) {
    $cmd = Get-Command "clang++" -CommandType Application -ErrorAction SilentlyContinue |
           Select-Object -First 1
    if ($cmd) { $linkerPath = $cmd.Source }
}
$script:ClangPaths = @()
if ($linkerPath) {
    $script:ClangPaths += $linkerPath
    $script:ClangPaths += ($linkerPath -replace '\\', '/')
    # W2: the driver prefers lld/lld-link when one is installed; golden records
    # were frozen with the compiler driver, so pin VYN_LINKER to the same linker.
    $env:VYN_LINKER = $linkerPath
}

function Test-BytesEqual([byte[]]$a, [byte[]]$b) {
    if ($a.Length -ne $b.Length) { return $false }
    for ($i = 0; $i -lt $a.Length; $i++) {
        if ($a[$i] -ne $b[$i]) { return $false }
    }
    return $true
}

function Read-Bytes([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return ,[byte[]]@() }
    return ,[System.IO.File]::ReadAllBytes($path)
}

function Get-Sha([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return "-" }
    return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
}

function Get-Size([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { return 0 }
    return (Get-Item -LiteralPath $path).Length
}

# Read a length-prefixed record file: "@@ <key> <nbytes> <exit>\n" + n bytes.
function Read-Records([string]$path) {
    $map = @{}
    if (-not (Test-Path -LiteralPath $path)) { return $map }
    $b = [System.IO.File]::ReadAllBytes($path)
    $i = 0
    while ($i -lt $b.Length) {
        $j = $i
        while ($j -lt $b.Length -and $b[$j] -ne 10) { $j++ }
        if ($j -ge $b.Length) { throw ("truncated record header in " + $path) }
        $hdr = [System.Text.Encoding]::UTF8.GetString($b, $i, $j - $i)
        $parts = $hdr.Split(' ')
        if ($parts.Count -ne 4 -or $parts[0] -ne "@@") { throw ("bad record header in " + $path + ": " + $hdr) }
        $key = $parts[1]
        $n = [int]$parts[2]
        $exit = [int]$parts[3]
        $start = $j + 1
        if ($start + $n -gt $b.Length) { throw ("truncated record body in " + $path + ": " + $key) }
        $seg = New-Object byte[] $n
        if ($n -gt 0) { [Array]::Copy($b, $start, $seg, 0, $n) }
        $map[$key] = @($exit, $seg)
        $i = $start + $n
    }
    return $map
}

function Read-Tsv([string]$path) {
    $map = @{}
    if (-not (Test-Path -LiteralPath $path)) { return $map }
    foreach ($line in (Get-Content -LiteralPath $path)) {
        if ($line -eq "") { continue }
        $f = $line.Split("`t")
        $map[$f[0]] = $f
    }
    return $map
}

# Show the first differing line of a byte pair (lossy decode is enough here).
function Describe-Diff([byte[]]$expected, [byte[]]$actual) {
    $n = [Math]::Min($expected.Length, $actual.Length)
    $off = -1
    for ($i = 0; $i -lt $n; $i++) {
        if ($expected[$i] -ne $actual[$i]) { $off = $i; break }
    }
    if ($off -lt 0) { $off = $n }
    $es = $script:Latin1.GetString($expected)
    $as = $script:Latin1.GetString($actual)
    $prefix = $es.Substring(0, [Math]::Min($off, $es.Length))
    $line = 1
    for ($i = 0; $i -lt $prefix.Length; $i++) { if ($prefix[$i] -eq "`n") { $line++ } }
    $el = if (($line - 1) -lt $es.Split("`n").Count) { $es.Split("`n")[$line - 1] } else { "<EOF>" }
    $al = if (($line - 1) -lt $as.Split("`n").Count) { $as.Split("`n")[$line - 1] } else { "<EOF>" }
    $msg = "byte " + $off + " (line " + $line + "; expected " + $expected.Length + " B, actual " + $actual.Length + " B)"
    return @($msg, $el, $al)
}

function Get-FixtureDir([string]$rel) {
    return [System.IO.Path]::GetDirectoryName($rel).Replace('\', '/')
}

function Get-ModeArgs([string]$mode, [string]$rel, [string]$objPath, [string]$outFile) {
    $dir = Get-FixtureDir $rel
    $inc = @("-I", $dir)
    if ($VymDir -ne "") { $inc += @("-I", $VymDir) }
    switch ($mode) {
        "lex"    { return @("--lex", $rel) + $inc }
        "tokens" { return @("--tokens", $rel) + $inc }
        "ast"    { return @("--ast", $rel) + $inc }
        "hir"    { return @("--hir", $rel) + $inc }
        "mir"    { return @("--mir", $rel) + $inc }
        "llvm"   { return @("--llvm", $rel) + $inc }
        "c"      { return @($rel) + $inc + @("-c", "-o", $objPath) }
        "o"      { return @($rel) + $inc + @("-o", $outFile) }
        "run"    { return @("--run", $rel) }
        "link"   { return @($rel) + $inc + @("-o", $objPath) }
    }
    throw ("unknown mode " + $mode)
}

# --- scratch -------------------------------------------------------------------
$tempBase = $TempRoot
if ($tempBase -eq "") { $tempBase = [System.IO.Path]::GetTempPath() }
New-Item -ItemType Directory -Force -Path $tempBase | Out-Null
$stamp = Get-Date -Format "yyyyMMdd_HHmmss_fff"
$work = Join-Path $tempBase ("h93check_" + $stamp + "_" + $PID)
New-Item -ItemType Directory -Force -Path $work | Out-Null

$script:Total = 0
$script:Failed = 0
$script:Section = ""
$script:Reported = 0

function Begin-Section([string]$name) {
    $script:Section = $name
    $script:Reported = 0
}

function Report-Fail([string]$rel, [string]$detail, [string]$extra, [string]$extra2) {
    $script:Failed++
    if ($script:Reported -lt $MaxReport) {
        Write-Output ("  FAIL [" + $script:Section + "] " + $rel + ": " + $detail)
        if ($extra -ne $null -and $extra -ne "") { Write-Output ("       exp: " + $extra) }
        if ($extra2 -ne $null -and $extra2 -ne "") { Write-Output ("       act: " + $extra2) }
        $script:Reported++
    } elseif ($script:Reported -eq $MaxReport) {
        Write-Output ("  ... further [" + $script:Section + "] failures not shown")
        $script:Reported++
    }
}

function Check-Record([string]$rel, $goldenRec, [int]$exit, [byte[]]$actual) {
    $script:Total++
    if ($goldenRec -eq $null) {
        Report-Fail $rel "no golden record" "" ""
        return
    }
    # An exception record is an oracle crash: there is no reference output, so
    # the only requirement is that the port does not reproduce the crash.
    $section = $script:Section.TrimStart('-')
    $exKey = $section + "|" + $rel
    if ($script:Exceptions.ContainsKey($exKey)) {
        if ($goldenRec[0] -ge 0) {
            Report-Fail $rel ("exception recorded but golden exit is " + $goldenRec[0]) "" ""
            return
        }
        if ($exit -lt 0) {
            Report-Fail $rel ("port crashed (" + $exit + ") on an oracle-crash fixture") "" ""
        }
        return
    }
    if ($goldenRec[0] -ne $exit) {
        Report-Fail $rel ("exit expected " + $goldenRec[0] + ", actual " + $exit) "" ""
        return
    }
    if (-not (Test-BytesEqual $goldenRec[1] $actual)) {
        $d = Describe-Diff $goldenRec[1] $actual
        Report-Fail $rel ("output differs at " + $d[0]) $d[1] $d[2]
        return
    }
}

function Check-HashInfo([string]$rel, [string]$what, [string]$expectedSha, [long]$expectedSize,
                        [bool]$exists, [string]$sha, [long]$size) {
    $script:Total++
    if ($expectedSha -eq "-") {
        if ($exists) {
            Report-Fail $rel ($what + " should not exist, but was written") "" ""
        }
        return
    }
    if (-not $exists) {
        Report-Fail $rel ($what + " missing") "" ""
        return
    }
    if ($sha -ne $expectedSha -or $size -ne $expectedSize) {
        Report-Fail $rel ($what + " differs") ($expectedSha + " (" + $expectedSize + " B)") ($sha + " (" + $size + " B)")
    }
}

# One worker item = one fixture invocation.  It runs entirely inside the job's
# own directory (`<mode>_j<N>` under the run root) with its own `tmp` directory
# as TEMP/TMP, so several copies can run at once without sharing scratch files,
# `out.obj`/`app.exe` or side-effect files.
$script:Worker = {
    $j = $_
    $cfg = $j.Cfg
    $lat = [System.Text.Encoding]::GetEncoding(28591)
    $rtp = $cfg.rtPaths
    $clp = $cfg.clangPaths
    $timeoutMs = [int]$cfg.timeoutSec * 1000

    function W-Quote([string]$s) {
        if ($s -match '[\s"]') { return '"' + ($s -replace '"', '\"') + '"' }
        return $s
    }
    function W-Merged([string]$exe, [string[]]$argList, [string]$outPath, [string]$tmpDir) {
        Remove-Item -LiteralPath $outPath -ErrorAction SilentlyContinue
        $line = '"' + $exe + '"'
        foreach ($a in $argList) { $line += " " + (W-Quote $a) }
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = (Join-Path $env:SystemRoot "System32\cmd.exe")
        $psi.Arguments = '/d /s /c "' + $line + ' > "' + $outPath + '" 2>&1"'
        $psi.UseShellExecute = $false
        $psi.CreateNoWindow = $true
        $psi.EnvironmentVariables["TEMP"] = $tmpDir
        $psi.EnvironmentVariables["TMP"] = $tmpDir
        $p = New-Object System.Diagnostics.Process
        $p.StartInfo = $psi
        if (-not $p.Start()) { throw ("cannot start Cmd for " + $exe) }
        $p.WaitForExit()
        $code = $p.ExitCode
        $p.Dispose()
        return $code
    }
    function W-Separate([string]$exe, [string[]]$argList, [string]$outPath,
                        [string]$errPath, [string]$workingDir, [string]$tmpDir) {
        Remove-Item -LiteralPath $outPath, $errPath -ErrorAction SilentlyContinue
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $exe
        $psi.WorkingDirectory = $workingDir
        $psi.UseShellExecute = $false
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.RedirectStandardInput = $true
        $psi.CreateNoWindow = $true
        $psi.EnvironmentVariables["TEMP"] = $tmpDir
        $psi.EnvironmentVariables["TMP"] = $tmpDir
        $psi.Arguments = (@($argList | ForEach-Object { W-Quote $_ }) -join " ")
        $p = New-Object System.Diagnostics.Process
        $p.StartInfo = $psi
        if (-not $p.Start()) { throw ("cannot start " + $exe) }
        $p.StandardInput.Close()
        $fsOut = [System.IO.File]::Create($outPath)
        $fsErr = [System.IO.File]::Create($errPath)
        $tOut = $p.StandardOutput.BaseStream.CopyToAsync($fsOut)
        $tErr = $p.StandardError.BaseStream.CopyToAsync($fsErr)
        if (-not $p.WaitForExit($timeoutMs)) {
            try { $p.Kill() } catch { }
            $p.WaitForExit()
        }
        $tOut.Wait()
        $tErr.Wait()
        $fsOut.Dispose()
        $fsErr.Dispose()
        $code = $p.ExitCode
        $p.Dispose()
        return $code
    }
    function W-Bytes([string]$path) {
        if (-not (Test-Path -LiteralPath $path)) { return ,[byte[]]@() }
        return ,[System.IO.File]::ReadAllBytes($path)
    }
    function W-Normalize([byte[]]$bytes, [string]$root) {
        if ($bytes.Length -eq 0) { return ,[byte[]]@() }
        $s = $lat.GetString($bytes)
        $s = $s.Replace($root, "<OUT>")
        $s = $s.Replace(($root -replace '\\', '/'), "<OUT>")
        foreach ($p in $rtp) { $s = $s.Replace($p, "<RT>") }
        foreach ($p in $clp) { $s = $s.Replace($p, "<CLANG>") }
        $s = $s.Replace(" -Wl,/Brepro", "")
        # Hecate: fold generated file names and separators so a diagnostic is
        # identical on Windows (`out.obj`, `app__tmp.obj`, `app.exe`, `\`) and
        # Linux (`out.o`, `app__tmp.o`, `app`, `/`).  Only diagnostics pass
        # through here; objects, .i files and run output stay byte-exact.
        $s = [regex]::Replace($s, '(?<=[A-Za-z0-9_.>])\\(?=[A-Za-z0-9_.-]+\.(?:vym|obj|o|exe)\b)', '/')
        $s = $s.Replace("out.obj", "<OBJ>")
        $s = $s.Replace("out.o", "<OBJ>")
        $s = $s.Replace("app__tmp.obj", "<TMPOBJ>")
        $s = $s.Replace("app__tmp.o", "<TMPOBJ>")
        $s = $s.Replace("<OUT>/app.exe", "<EXE>")
        $s = $s.Replace("<OUT>/app", "<EXE>")
        $s = $s.Replace("`r`n", "`n")
        if ($s.EndsWith("`n")) { $s = $s.Substring(0, $s.Length - 1) }
        return ,$lat.GetBytes($s + "`n")
    }
    function W-Info([string]$path) {
        if (-not (Test-Path -LiteralPath $path)) {
            return [pscustomobject]@{ Exists = $false; Sha = "-"; Size = [long]0 }
        }
        $sha = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        $size = [long](Get-Item -LiteralPath $path).Length
        return [pscustomobject]@{ Exists = $true; Sha = $sha; Size = $size }
    }

    $tmpDir = Join-Path $j.Dir "tmp"
    New-Item -ItemType Directory -Force -Path $j.Dir, $tmpDir | Out-Null
    $res = [ordered]@{
        Index = $j.Index; Rel = $j.Rel; Mode = $j.Mode; Exit = 0
        Text = ,[byte[]]@()
        ObjExists = $false; ObjSha = "-"; ObjSize = [long]0
        VymExists = $false; VymSha = "-"; VymSize = [long]0
        PreExists = $false; PreSha = "-"; PreSize = [long]0
        Out = ,[byte[]]@(); Err = ,[byte[]]@()
        ExeExists = $false; ExecRan = $false; ExecExit = 0
        ExecOut = ,[byte[]]@(); ExecErr = ,[byte[]]@()
        Side = @{}
    }

    if ($j.Mode -eq "c") {
        Remove-Item -LiteralPath $j.Obj, $j.Vym -ErrorAction SilentlyContinue
        $code = W-Merged $cfg.driverPath $j.Args $j.Capture $tmpDir
        $res.Exit = $code
        $res.Text = W-Normalize (W-Bytes $j.Capture) $j.Dir
        $oi = W-Info $j.Obj
        $res.ObjExists = $oi.Exists; $res.ObjSha = $oi.Sha; $res.ObjSize = $oi.Size
        $vi = W-Info $j.Vym
        $res.VymExists = $vi.Exists; $res.VymSha = $vi.Sha; $res.VymSize = $vi.Size
    } elseif ($j.Mode -eq "o") {
        Remove-Item -LiteralPath $j.Pre -ErrorAction SilentlyContinue
        $code = W-Merged $cfg.driverPath $j.Args $j.Capture $tmpDir
        $res.Exit = $code
        $res.Text = W-Normalize (W-Bytes $j.Capture) $j.Dir
        $pi = W-Info $j.Pre
        $res.PreExists = $pi.Exists; $res.PreSha = $pi.Sha; $res.PreSize = $pi.Size
    } elseif ($j.Mode -eq "run") {
        New-Item -ItemType Directory -Force -Path $j.RunCwd | Out-Null
        $res.Exit = W-Separate $cfg.driverPath $j.Args $j.Out $j.Err $j.RunCwd $tmpDir
        $res.Out = W-Bytes $j.Out
        $res.Err = W-Bytes $j.Err
    } elseif ($j.Mode -eq "link") {
        Remove-Item -LiteralPath $j.Exe -ErrorAction SilentlyContinue
        $code = W-Merged $cfg.driverPath $j.Args $j.Capture $tmpDir
        $res.Exit = $code
        $res.Text = W-Normalize (W-Bytes $j.Capture) $j.Dir
        $res.ExeExists = Test-Path -LiteralPath $j.Exe
        if ($j.RunExe -and $code -eq 0 -and $res.ExeExists) {
            New-Item -ItemType Directory -Force -Path $j.ExecCwd | Out-Null
            $rc = W-Separate $j.Exe @() $j.Out $j.Err $j.ExecCwd $tmpDir
            $res.ExecRan = $true
            $res.ExecExit = $rc
            $res.ExecOut = W-Bytes $j.Out
            $res.ExecErr = W-Bytes $j.Err
            $side = @{}
            foreach ($f in (Get-ChildItem -LiteralPath $j.ExecCwd -Recurse -File | Sort-Object FullName)) {
                $name = $f.FullName.Substring($j.ExecCwd.Length).TrimStart('\', '/').Replace('\', '/')
                $side[$name] = [System.IO.File]::ReadAllBytes($f.FullName)
            }
            $res.Side = $side
        }
    } else {
        $code = W-Merged $cfg.driverPath $j.Args $j.Capture $tmpDir
        $res.Exit = $code
        $res.Text = W-Normalize (W-Bytes $j.Capture) $j.Dir
    }

    return [pscustomobject]$res
}

function Invoke-ParallelJobs([object[]]$jobs) {
    $results = New-Object System.Collections.Generic.List[object]
    $w = $script:Worker
    $jobs | ForEach-Object -Parallel $w -ThrottleLimit $Parallel | ForEach-Object {
        $results.Add($_)
        if ($results.Count % 250 -eq 0) {
            Write-Host ("       " + $results.Count + " / " + $jobs.Count)
        }
    }
    return @($results | Sort-Object Index)
}

$script:WorkerCfg = @{
    driverPath = $driverPath
    timeoutSec = $TimeoutSec
    rtPaths    = @($script:RtPaths)
    clangPaths = @($script:ClangPaths)
}

# --- 1. dump modes -------------------------------------------------------------
$dumpModes = @("lex", "tokens", "ast", "hir", "mir", "llvm")
foreach ($mode in $dumpModes) {
    if (-not $modeSet.ContainsKey($mode)) { continue }
    $file = Join-Path $goldenDir ("dump/" + $mode + ".txt")
    if (-not (Test-Path -LiteralPath $file)) { Fail ("golden section missing: dump/" + $mode + ".txt") }
    Begin-Section ("--" + $mode)
    Write-Output ("[" + $mode + "] " + $all.Count + " fixtures ...")
    $recs = Read-Records $file
    $jobs = New-Object System.Collections.Generic.List[object]
    $idx = 0
    foreach ($rel in $all) {
        $dir = Join-Path $work ($mode + "_j" + $idx)
        $jobs.Add([pscustomobject]@{
            Index = $idx; Rel = $rel; Mode = $mode; Dir = $dir; Cfg = $script:WorkerCfg
            Capture = (Join-Path $dir "capture.txt")
            Args = @(Get-ModeArgs $mode $rel "" "")
        })
        $idx++
    }
    $results = Invoke-ParallelJobs $jobs.ToArray()
    foreach ($r in $results) {
        Check-Record $r.Rel $recs[$r.Rel] $r.Exit $r.Text
    }
}

# --- 2. -c: merged output + object/.vym hash -----------------------------------
if ($modeSet.ContainsKey("c")) {
    $file = Join-Path $goldenDir "compile/c.txt"
    $tsvPath = Join-Path $goldenDir "compile/objects.tsv"
    if (-not (Test-Path -LiteralPath $file)) { Fail "golden section missing: compile/c.txt" }
    Begin-Section "-c"
    Write-Output ("[c] " + $all.Count + " fixtures ...")
    $recs = Read-Records $file
    $tsv = Read-Tsv $tsvPath
    $jobs = New-Object System.Collections.Generic.List[object]
    $idx = 0
    foreach ($rel in $all) {
        $dir = Join-Path $work ("c_j" + $idx)
        $obj = Join-Path $dir "out.obj"
        $vym = Join-Path $dir "out.vym"
        $jobs.Add([pscustomobject]@{
            Index = $idx; Rel = $rel; Mode = "c"; Dir = $dir; Cfg = $script:WorkerCfg
            Capture = (Join-Path $dir "capture.txt"); Obj = $obj; Vym = $vym
            Args = @(Get-ModeArgs "c" $rel $obj "")
        })
        $idx++
    }
    $results = Invoke-ParallelJobs $jobs.ToArray()
    foreach ($r in $results) {
        Check-Record $r.Rel $recs[$r.Rel] $r.Exit $r.Text
        $row = $tsv[$r.Rel]
        if ($row -eq $null) { Report-Fail $r.Rel "no golden object row" "" ""; continue }
        Check-HashInfo $r.Rel "object" $row[1] ([long]$row[2]) $r.ObjExists $r.ObjSha $r.ObjSize
        Check-HashInfo $r.Rel "module interface" $row[3] ([long]$row[4]) $r.VymExists $r.VymSha $r.VymSize
    }
}

# --- 3. -o *.i: merged output + preprocessed file hash -------------------------
if ($modeSet.ContainsKey("o")) {
    $file = Join-Path $goldenDir "compile/o.txt"
    $tsvPath = Join-Path $goldenDir "compile/preproc.tsv"
    if (-not (Test-Path -LiteralPath $file)) { Fail "golden section missing: compile/o.txt" }
    Begin-Section "-o"
    Write-Output ("[o] " + $all.Count + " fixtures ...")
    $recs = Read-Records $file
    $tsv = Read-Tsv $tsvPath
    $jobs = New-Object System.Collections.Generic.List[object]
    $idx = 0
    foreach ($rel in $all) {
        $dir = Join-Path $work ("o_j" + $idx)
        $pre = Join-Path $dir "out.i"
        $jobs.Add([pscustomobject]@{
            Index = $idx; Rel = $rel; Mode = "o"; Dir = $dir; Cfg = $script:WorkerCfg
            Capture = (Join-Path $dir "capture.txt"); Pre = $pre
            Args = @(Get-ModeArgs "o" $rel "" $pre)
        })
        $idx++
    }
    $results = Invoke-ParallelJobs $jobs.ToArray()
    foreach ($r in $results) {
        Check-Record $r.Rel $recs[$r.Rel] $r.Exit $r.Text
        $row = $tsv[$r.Rel]
        if ($row -eq $null) { Report-Fail $r.Rel "no golden preprocessed row" "" ""; continue }
        Check-HashInfo $r.Rel "preprocessed file" $row[1] ([long]$row[2]) $r.PreExists $r.PreSha $r.PreSize
    }
}

# --- 4. --run ------------------------------------------------------------------
if ($modeSet.ContainsKey("run")) {
    $fileOut = Join-Path $goldenDir "interp/stdout.txt"
    $fileErr = Join-Path $goldenDir "interp/stderr.txt"
    if (-not (Test-Path -LiteralPath $fileOut)) { Fail "golden section missing: interp/stdout.txt" }
    Begin-Section "--run"
    $interp = @($all | Where-Object { $_ -like "selfhost/corpus/interp/*" })
    Write-Output ("[run] " + $interp.Count + " fixtures ...")
    $recsOut = Read-Records $fileOut
    $recsErr = Read-Records $fileErr
    $jobs = New-Object System.Collections.Generic.List[object]
    $idx = 0
    foreach ($rel in $interp) {
        $dir = Join-Path $work ("run_j" + $idx)
        $jobs.Add([pscustomobject]@{
            Index = $idx; Rel = $rel; Mode = "run"; Dir = $dir; Cfg = $script:WorkerCfg
            RunCwd = (Join-Path $dir "run")
            Out = (Join-Path $dir "i.out"); Err = (Join-Path $dir "i.err")
            Args = @(Get-ModeArgs "run" $rel "" "")
        })
        $idx++
    }
    $results = Invoke-ParallelJobs $jobs.ToArray()
    foreach ($r in $results) {
        Check-Record ($r.Rel + " (stdout)") $recsOut[$r.Rel] $r.Exit $r.Out
        Check-Record ($r.Rel + " (stderr)") $recsErr[$r.Rel] $r.Exit $r.Err
    }
}

# --- 5. link + run -------------------------------------------------------------
if ($modeSet.ContainsKey("link")) {
    $fileDiag = Join-Path $goldenDir "link/diag.txt"
    $fileOut = Join-Path $goldenDir "link/stdout.txt"
    $fileErr = Join-Path $goldenDir "link/stderr.txt"
    $fileSide = Join-Path $goldenDir "link/sideeffects.txt"
    $nondetPath = Join-Path $goldenDir "link/nondet.txt"
    if (-not (Test-Path -LiteralPath $fileDiag)) { Fail "golden section missing: link/diag.txt" }
    Begin-Section "link"
    $linkFixtures = @($all | Where-Object { $_ -like "selfhost/corpus/codegen/*" })
    Write-Output ("[link] " + $linkFixtures.Count + " fixtures ...")
    $recsDiag = Read-Records $fileDiag
    $recsOut = Read-Records $fileOut
    $recsErr = Read-Records $fileErr
    $recsSide = Read-Records $fileSide
    $nondet = @{}
    if (Test-Path -LiteralPath $nondetPath) {
        foreach ($line in (Get-Content -LiteralPath $nondetPath)) {
            if ($line -ne "") { $nondet[$line] = $true }
        }
    }
    $jobs = New-Object System.Collections.Generic.List[object]
    $idx = 0
    foreach ($rel in $linkFixtures) {
        $dir = Join-Path $work ("link_j" + $idx)
        $exe = Join-Path $dir "app.exe"
        $runExe = ($recsDiag.ContainsKey($rel) -and $recsDiag[$rel][0] -eq 0 -and
                   -not $nondet.ContainsKey($rel))
        $jobs.Add([pscustomobject]@{
            Index = $idx; Rel = $rel; Mode = "link"; Dir = $dir; Cfg = $script:WorkerCfg
            Capture = (Join-Path $dir "capture.txt"); Exe = $exe
            ExecCwd = (Join-Path $dir "exec")
            Out = (Join-Path $dir "l.out"); Err = (Join-Path $dir "l.err")
            RunExe = $runExe
            Args = @(Get-ModeArgs "link" $rel $exe "")
        })
        $idx++
    }
    $results = Invoke-ParallelJobs $jobs.ToArray()
    foreach ($r in $results) {
        Check-Record ($r.Rel + " (link)") $recsDiag[$r.Rel] $r.Exit $r.Text
        if ($recsDiag.ContainsKey($r.Rel) -and $recsDiag[$r.Rel][0] -eq 0 -and $r.Exit -eq 0 -and
            -not $nondet.ContainsKey($r.Rel)) {
            if (-not $r.ExeExists) {
                Report-Fail $r.Rel "link succeeded but wrote no executable" "" ""
            } else {
                Check-Record ($r.Rel + " (stdout)") $recsOut[$r.Rel] $r.ExecExit $r.ExecOut
                Check-Record ($r.Rel + " (stderr)") $recsErr[$r.Rel] $r.ExecExit $r.ExecErr
                $actual = $r.Side
                $expectedNames = New-Object System.Collections.Generic.List[string]
                foreach ($k in $recsSide.Keys) {
                    $bar = $k.IndexOf("|")
                    if ($bar -gt 0 -and $k.Substring(0, $bar) -eq $r.Rel) {
                        $expectedNames.Add($k.Substring($bar + 1))
                    }
                }
                foreach ($name in $expectedNames) {
                    $script:Total++
                    if (-not $actual.ContainsKey($name)) {
                        Report-Fail $r.Rel ("side-effect file missing: " + $name) "" ""
                    } elseif (-not (Test-BytesEqual $recsSide[$r.Rel + "|" + $name][1] $actual[$name])) {
                        Report-Fail $r.Rel ("side-effect file differs: " + $name) "" ""
                    }
                }
                foreach ($name in $actual.Keys) {
                    if (-not $expectedNames.Contains($name)) {
                        $script:Total++
                        Report-Fail $r.Rel ("unexpected side-effect file: " + $name) "" ""
                    }
                }
            }
        }
    }
}

# --- summary -------------------------------------------------------------------
Write-Output ("checks: " + $script:Total + ", failures: " + $script:Failed)
if ($script:Failed -ne 0) {
    Write-Output "--- GOLDEN CHECK FAIL ---"
    exit 1
}
Write-Output ("--- GOLDEN CHECK PASS (" + $all.Count + " fixtures) ---")
exit 0
