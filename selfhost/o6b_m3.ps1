# selfhost/o6b_m3.ps1 - O6b-M3 (Persephone): Itanium/LP64 ABI, mangling,
# vtable/RTTI/thunk and Linux interop gate.
#
# Checks, against a built `vyn_selfhost.exe` (with `--platform linux-x64`):
#   1. Layout: `selfhost/abi/o6b_m3_layout.vyn` vs the headerless C++
#      reference `o6b_m3_layout_ref.cpp` compiled for
#      `x86_64-unknown-linux-gnu`.  Compares every folded `t_*` sizeof/alignof
#      constant, the semantic `%struct.*` field layout (bases through `.base`
#      dsize types, explicit padding arrays ignored, offsets and sizes
#      recomputed from the LLVM types), the `%struct.*.base` definitions,
#      clang's `-fdump-record-layouts` sizes/aligns/dsizes, and the exact
#      normalized `_ZTV`/`_ZTI`/`_ZTS` globals and `_ZThn` thunk names.
#   2. Mangling: `selfhost/abi/o6b_m3_mangle.vyn` vs `o6b_m3_mangle_ref.cpp` on
#      Linux IR; the `_Z` function symbol sets must match modulo the two
#      documented O6a subsets (implicit default constructors Vyn emits only
#      where declared, and the accepted member-template parameter spelling
#      `_ZN7Counter4takeIiEET_S1_` vs clang `_ZN7Counter4takeIiEEiT_`).
#   3. Interop: compiles the std modules (`alloc`, `arena`, `vector`) and
#      `selfhost/abi/o6b_m3_interop_vyn.vyn` with the driver for
#      `--platform linux-x64`, compiles `o6b_m3_interop_cpp.cpp` with clang++
#      on Linux (via WSL on a Windows host), links with the Linux runtime and
#      runs the executable.  C++ calls Vyn's `vector<int32>` equivalent with
#      no shim, reads its 32-byte layout, and dispatches virtual methods
#      through Vyn's Itanium vtables (including a secondary-base override
#      through a `_ZThn` thunk).  Output must equal
#      `selfhost/abi/o6b_m3_interop_expected.txt`.
#
# Nothing here writes to the repository; compiler output lives in a private
# temporary directory.
#
# Usage (from the repository root):
#   pwsh -NoProfile -File selfhost/o6b_m3.ps1 -Driver <stage1>\vyn_selfhost.exe
#   ... -Clang D:\Cpp\Clang\bin\clang++.exe -LinuxClang clang++ -TempRoot <dir>

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$Clang = "clang++",
    [string]$LinuxClang = "clang++",
    [string]$TempRoot = "",
    [string]$LayoutFixture = "selfhost/abi/o6b_m3_layout.vyn",
    [string]$LayoutReference = "selfhost/abi/o6b_m3_layout_ref.cpp",
    [string]$MangleFixture = "selfhost/abi/o6b_m3_mangle.vyn",
    [string]$MangleReference = "selfhost/abi/o6b_m3_mangle_ref.cpp",
    [string]$VynInterop = "selfhost/abi/o6b_m3_interop_vyn.vyn",
    [string]$CppInterop = "selfhost/abi/o6b_m3_interop_cpp.cpp",
    [string]$Expected = "selfhost/abi/o6b_m3_interop_expected.txt",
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
foreach ($p in @($LayoutFixture, $LayoutReference, $MangleFixture, $MangleReference,
                 $VynInterop, $CppInterop, $Expected)) {
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { Fail ("fixture not found: " + $p) }
}

$clangCmd = Get-Command $Clang -CommandType Application -ErrorAction SilentlyContinue |
    Select-Object -First 1
if ($null -eq $clangCmd) { Fail ("clang++ not found: " + $Clang) }
$clangPath = $clangCmd.Source

$wslCmd = Get-Command wsl.exe -CommandType Application -ErrorAction SilentlyContinue |
    Select-Object -First 1
if ($null -eq $wslCmd) { Fail "wsl.exe not found (this gate runs the Linux interop executable in WSL)" }
$wslPath = $wslCmd.Source

$tempBase = $TempRoot
if ($tempBase -eq "") { $tempBase = [System.IO.Path]::GetTempPath() }
New-Item -ItemType Directory -Force -Path $tempBase | Out-Null
$runDir = Join-Path $tempBase ("o6b_m3_" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $runDir | Out-Null

function Invoke-Exe([string]$Exe, [string[]]$Argv) {
    $ErrorActionPreference = "Continue"
    $out = & $Exe @Argv 2>&1
    $rc = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    $lines = @($out | ForEach-Object { "$_" })
    return @{ Exit = $rc; Text = ($lines -join "`n") }
}

function Read-Lines([string]$Path) {
    return @([System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8) -split "`r?`n")
}

function Normalize([string]$Text) {
    if ($null -eq $Text) { return "" }
    return (($Text -replace "`r`n", "`n").TrimEnd("`n"))
}

function Convert-ToWslPath([string]$Path) {
    $full = [System.IO.Path]::GetFullPath($Path)
    if ($full -notmatch '^([A-Za-z]):\\(.*)$') {
        Fail ("cannot map path to WSL (not a drive path): " + $full)
    }
    $drive = $Matches[1].ToLower()
    $rest = $Matches[2] -replace '\\', '/'
    return ("/mnt/" + $drive + "/" + $rest)
}

function ShQuote([string]$s) {
    return "'" + ($s -replace "'", "'\''") + "'"
}

function Round-Up([int]$v, [int]$a) {
    if ($a -le 1) { return $v }
    return [int]([Math]::Ceiling($v / [double]$a) * $a)
}

function Parse-StructDefs([string[]]$Lines) {
    $defs = @{}
    foreach ($line in $Lines) {
        $m = [regex]::Match($line, '^%struct\.([A-Za-z0-9_.]+)\s*=\s*type\s*(<\{|\{)\s*(.*?)\s*(\}>|\})$')
        if ($m.Success) {
            $packed = ($m.Groups[2].Value -eq '<{')
            $body = $m.Groups[3].Value.Trim()
            $fields = @()
            if ($body -ne "") {
                $fields = @($body -split ',' | ForEach-Object { $_.Trim() })
            }
            $defs[$m.Groups[1].Value] = @{ Packed = $packed; Fields = $fields }
        }
    }
    return $defs
}

function Get-TypeLayout([string]$Token, $Defs, $Memo, [int]$Depth) {
    if ($Depth -gt 64) { return $null }
    switch -Regex ($Token) {
        '^ptr$'   { return @{ Size = 8; Align = 8 } }
        '^i8$'    { return @{ Size = 1; Align = 1 } }
        '^i16$'   { return @{ Size = 2; Align = 2 } }
        '^i32$'   { return @{ Size = 4; Align = 4 } }
        '^i64$'   { return @{ Size = 8; Align = 8 } }
        '^i128$'  { return @{ Size = 16; Align = 16 } }
        '^float$' { return @{ Size = 4; Align = 4 } }
        '^double$'{ return @{ Size = 8; Align = 8 } }
        '^\[\s*(\d+)\s*x\s*i8\s*\]$' {
            return @{ Size = [int]$Matches[1]; Align = 1 }
        }
    }
    if ($Token -match '^%struct\.(.+)$') {
        return Get-StructLayout $Matches[1] $Defs $Memo ($Depth + 1)
    }
    return $null
}

function Get-StructLayout([string]$Name, $Defs, $Memo, [int]$Depth = 0) {
    if ($Memo.ContainsKey($Name)) { return $Memo[$Name] }
    if (-not $Defs.ContainsKey($Name)) { return $null }
    $def = $Defs[$Name]
    # Install a provisional entry to break any accidental recursion.
    $Memo[$Name] = @{ Size = 0; Align = 1; Fields = @() }
    $off = 0
    $maxAlign = 1
    $sem = New-Object System.Collections.Generic.List[string]
    foreach ($f in $def.Fields) {
        $tl = Get-TypeLayout $f $Defs $Memo 0
        if ($null -eq $tl) {
            $Memo.Remove($Name)
            return $null
        }
        if ($def.Packed) {
            $at = $off
        } else {
            $at = Round-Up $off $tl.Align
            if ($tl.Align -gt $maxAlign) { $maxAlign = $tl.Align }
        }
        if ($f -notmatch '^\[\s*\d+\s*x\s*i8\s*\]$') {
            $sem.Add($f + "@" + $at)
        }
        $off = $at + $tl.Size
    }
    if ($def.Packed) {
        $size = $off
        $align = 1
    } else {
        $align = $maxAlign
        $size = Round-Up $off $align
    }
    $res = @{ Size = $size; Align = $align; Fields = @($sem) }
    $Memo[$Name] = $res
    return $res
}

function Get-ConstantFns([string[]]$Lines) {
    $map = @{}
    $i = 0
    while ($i -lt $Lines.Count) {
        $m = [regex]::Match($Lines[$i], '^define\s+(?:dso_local\s+)?i64\s+@(t_[A-Za-z0-9_]+)\([^)]*\)[^{]*\{')
        if ($m.Success) {
            $name = $m.Groups[1].Value
            $j = $i + 1
            $ret = $null
            while ($j -lt $Lines.Count -and $Lines[$j] -notmatch '^\}') {
                $r = [regex]::Match($Lines[$j], '^\s*ret\s+i64\s+(-?\d+)\s*$')
                if ($r.Success) {
                    if ($null -ne $ret) { $ret = "<multiple>" }
                    else { $ret = [int64]$r.Groups[1].Value }
                }
                $j++
            }
            if ($null -ne $ret) { $map[$name] = $ret }
            $i = $j
        }
        $i++
    }
    return $map
}

function Get-ZLines([string[]]$Lines, [string]$Pattern) {
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($line in $Lines) {
        if ($line -match $Pattern) {
            $n = ($line -replace '@"([^"]+)"', '@$1')
            $n = ($n -replace '\s+', ' ').Trim()
            $out.Add($n)
        }
    }
    return @($out | Sort-Object -Unique)
}

function Get-FunctionZSymbols([string[]]$Lines) {
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($line in $Lines) {
        if ($line -match '^(?:define|declare)\s.*@(?:"([^"]+)"|([A-Za-z0-9_$.]+))\(') {
            $n = if ($Matches[1]) { $Matches[1] } else { $Matches[2] }
            if ($n -like '_Z*') { $out.Add($n) }
        }
    }
    return @($out | Sort-Object -Unique)
}

function Get-ThunkNames([string[]]$Lines) {
    $out = New-Object System.Collections.Generic.List[string]
    $text = ($Lines -join "`n")
    foreach ($m in [regex]::Matches($text, '_ZThn[A-Za-z0-9_]+')) {
        $out.Add($m.Value)
    }
    return @($out | Sort-Object -Unique)
}

function Get-RecordLayoutDump([string]$ClangExe, [string]$RefAbs) {
    $r = Invoke-Exe $ClangExe @(
        "-target", "x86_64-unknown-linux-gnu", "-std=c++17",
        "-Xclang", "-fdump-record-layouts", "-fsyntax-only", $RefAbs
    )
    if ($r.Exit -ne 0) {
        Fail ("clang++ record-layout dump failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $map = @{}
    $cur = $null
    foreach ($line in ($r.Text -split "`n")) {
        $m = [regex]::Match($line, '^\s*\d+\s+\|\s+struct\s+([A-Za-z0-9_]+)(?:\s+\(empty\))?\s*$')
        if ($m.Success) { $cur = $m.Groups[1].Value; continue }
        $m = [regex]::Match($line, '\[\s*sizeof=(\d+),\s*dsize=(\d+),\s*align=(\d+)')
        if ($m.Success -and $cur) {
            $map[$cur] = @{
                Size = [int]$m.Groups[1].Value;
                DSize = [int]$m.Groups[2].Value;
                Align = [int]$m.Groups[3].Value
            }
            $cur = $null
        }
    }
    return $map
}

$problems = New-Object System.Collections.Generic.List[string]
function Add-Problem([string]$msg) {
    $problems.Add($msg) | Out-Null
}

try {
    # =====================================================================
    # 1. Itanium/LP64 polymorphic layout, vtable, RTTI and thunks
    # =====================================================================
    $layoutAbs = (Resolve-Path -LiteralPath $LayoutFixture).Path
    $layoutRefAbs = (Resolve-Path -LiteralPath $LayoutReference).Path
    $vynLayoutLl = Join-Path $runDir "layout_vyn.ll"
    $r = Invoke-Exe $driverPath @("--platform", "linux-x64", "--llvm", $layoutAbs, "-o", $vynLayoutLl)
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $vynLayoutLl -PathType Leaf)) {
        Fail ("Vyn linux-x64 layout IR compile failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $refLayoutLl = Join-Path $runDir "layout_ref.ll"
    $r = Invoke-Exe $clangPath @(
        "-target", "x86_64-unknown-linux-gnu", "-std=c++17",
        "-S", "-emit-llvm", "-O0", "-o", $refLayoutLl, $layoutRefAbs
    )
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $refLayoutLl -PathType Leaf)) {
        Fail ("clang++ linux layout reference compile failed (exit " + $r.Exit + "): " + $r.Text)
    }

    $vynLines = Read-Lines $vynLayoutLl
    $refLines = Read-Lines $refLayoutLl

    $vynConst = Get-ConstantFns $vynLines
    $refConst = Get-ConstantFns $refLines
    $layoutClasses = @(
        "Plain", "User", "Ctor", "A", "B", "C", "D", "Poly", "DP", "NP", "DP2",
        "Empty", "E2", "EB", "EmptyPoly", "EB2", "P", "PkP", "PD", "P2", "P2UD",
        "BigAlign", "DerivedBig", "DtorA", "DtorB", "DtorC", "DtorD",
        "PureB", "PureD", "KD", "KC"
    )
    foreach ($name in ($refConst.Keys | Sort-Object)) {
        if (-not $vynConst.ContainsKey($name)) { Add-Problem ("missing Vyn constant " + $name) }
        elseif ($vynConst[$name] -ne $refConst[$name]) {
            Add-Problem ("constant " + $name + ": vyn=" + $vynConst[$name] + " clang=" + $refConst[$name])
        }
    }
    foreach ($name in ($vynConst.Keys | Sort-Object)) {
        if (-not $refConst.ContainsKey($name)) { Add-Problem ("extra Vyn constant " + $name) }
    }
    if ($refConst.Count -eq 0) { Add-Problem "no t_* constants found in layout reference IR" }

    # --- semantic struct layout (offsets/size) from both IR modules ----------
    $vynDefs = Parse-StructDefs $vynLines
    $refDefs = Parse-StructDefs $refLines
    $vynMemo = @{}
    $refMemo = @{}
    foreach ($name in ($refDefs.Keys | Sort-Object)) {
        $rd = $refDefs[$name]
        if ($name -like '*.base') {
            if (-not $vynDefs.ContainsKey($name)) {
                Add-Problem ("Vyn IR missing base type %struct." + $name)
                continue
            }
            $vd = $vynDefs[$name]
            if (($vd.Fields -join ', ') -ne ($rd.Fields -join ', ') -or $vd.Packed -ne $rd.Packed) {
                Add-Problem ("base type %struct." + $name + " differs: vyn={" +
                             ($vd.Fields -join ', ') + "} clang={" + ($rd.Fields -join ', ') + "}")
            }
            continue
        }
        if (-not $vynDefs.ContainsKey($name)) {
            Add-Problem ("Vyn IR missing type %struct." + $name)
            continue
        }
        $vl = Get-StructLayout $name $vynDefs $vynMemo
        $rl = Get-StructLayout $name $refDefs $refMemo
        if ($null -eq $vl -or $null -eq $rl) {
            Add-Problem ("cannot compute layout for %struct." + $name)
            continue
        }
        if ($vl.Size -ne $rl.Size) {
            Add-Problem ("struct " + $name + " size differs: vyn=" + $vl.Size + " clang=" + $rl.Size)
        }
        if (($vl.Fields -join ', ') -ne ($rl.Fields -join ', ')) {
            Add-Problem ("struct " + $name + " fields differ: vyn=[" + ($vl.Fields -join ', ') +
                         "] clang=[" + ($rl.Fields -join ', ') + "]")
        }
    }

    # --- clang -fdump-record-layouts cross-check against Vyn constants -------
    $dump = Get-RecordLayoutDump $clangPath $layoutRefAbs
    foreach ($name in $layoutClasses) {
        if (-not $dump.ContainsKey($name)) {
            Add-Problem ("clang record-layout dump missing struct " + $name)
            continue
        }
        $d = $dump[$name]
        $sn = "t_" + $name + "_size"
        $an = "t_" + $name + "_align"
        if (-not $vynConst.ContainsKey($sn) -or $vynConst[$sn] -ne $d.Size) {
            Add-Problem ("record layout " + $name + " sizeof: vyn=" +
                         $(if ($vynConst.ContainsKey($sn)) { $vynConst[$sn] } else { "<missing>" }) +
                         " clang-dump=" + $d.Size)
        }
        if (-not $vynConst.ContainsKey($an) -or $vynConst[$an] -ne $d.Align) {
            Add-Problem ("record layout " + $name + " alignof: vyn=" +
                         $(if ($vynConst.ContainsKey($an)) { $vynConst[$an] } else { "<missing>" }) +
                         " clang-dump=" + $d.Align)
        }
        $baseName = $name + ".base"
        if ($vynDefs.ContainsKey($baseName)) {
            $bl = Get-StructLayout $baseName $vynDefs $vynMemo
            if ($null -ne $bl -and $bl.Size -ne $d.DSize) {
                Add-Problem ("record layout " + $name + " dsize: vyn .base=" +
                             $bl.Size + " clang-dump=" + $d.DSize)
            }
        }
    }

    # --- Itanium vtable/RTTI/type-name globals must match clang exactly ------
    $vynGlobals = Get-ZLines $vynLines '^@_Z(TV|TI|TS)'
    $refGlobals = Get-ZLines $refLines '^@_Z(TV|TI|TS)'
    if ($refGlobals.Count -eq 0) { Add-Problem "no _ZTV/_ZTI/_ZTS globals in clang reference IR" }
    if ($vynGlobals.Count -ne $refGlobals.Count) {
        Add-Problem ("_ZTV/_ZTI/_ZTS global count differs: vyn=" + $vynGlobals.Count +
                     " clang=" + $refGlobals.Count)
    }
    foreach ($g in $refGlobals) {
        if ($vynGlobals -notcontains $g) { Add-Problem ("Vyn IR missing/different global: " + $g) }
    }
    foreach ($g in $vynGlobals) {
        if ($refGlobals -notcontains $g) { Add-Problem ("extra Vyn global: " + $g) }
    }

    # --- secondary-base thunk names and D1/D0 bodies -------------------------
    $vynThunks = Get-ThunkNames $vynLines
    $refThunks = Get-ThunkNames $refLines
    if ($vynThunks.Count -eq 0) { Add-Problem "no _ZThn thunks found in Vyn layout IR" }
    if (($vynThunks -join ',') -ne ($refThunks -join ',')) {
        Add-Problem ("thunk names differ: vyn=[" + ($vynThunks -join ',') +
                     "] clang=[" + ($refThunks -join ',') + "]")
    }
    $vynLayoutText = ($vynLines -join "`n")
    if ($vynLayoutText -notmatch '(?s)define[^\n]*@"_ZThn16_N5DtorCD1Ev"\([^\n]*\)\s*\{.*?call void @"_ZN5DtorCD2Ev"') {
        Add-Problem "DtorC secondary-base D1 thunk missing or does not call D2"
    }
    if ($vynLayoutText -notmatch '(?s)define[^\n]*@"_ZThn16_N5DtorCD0Ev"\([^\n]*\)\s*\{.*?call void @"_ZN5DtorCD0Ev"') {
        Add-Problem "DtorC secondary-base D0 thunk missing or does not call D0"
    }
    if ($vynLayoutText -notmatch '(?s)define void @"_ZN5DtorAD0Ev"\(ptr %arg0\)\s*\{.*?call void @"_ZN5DtorAD2Ev"') {
        Add-Problem "DtorA deleting destructor D0 missing or does not call D2"
    }

    # =====================================================================
    # 2. Itanium mangling
    # =====================================================================
    $mangleAbs = (Resolve-Path -LiteralPath $MangleFixture).Path
    $mangleRefAbs = (Resolve-Path -LiteralPath $MangleReference).Path
    $vynMangleLl = Join-Path $runDir "mangle_vyn.ll"
    $r = Invoke-Exe $driverPath @("--platform", "linux-x64", "--llvm", $mangleAbs, "-o", $vynMangleLl)
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $vynMangleLl -PathType Leaf)) {
        Fail ("Vyn linux-x64 mangling IR compile failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $refMangleLl = Join-Path $runDir "mangle_ref.ll"
    $r = Invoke-Exe $clangPath @(
        "-target", "x86_64-unknown-linux-gnu", "-std=c++17",
        "-S", "-emit-llvm", "-O0", "-o", $refMangleLl, $mangleRefAbs
    )
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $refMangleLl -PathType Leaf)) {
        Fail ("clang++ linux mangling reference compile failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $vynMSyms = Get-FunctionZSymbols (Read-Lines $vynMangleLl)
    $refMSyms = Get-FunctionZSymbols (Read-Lines $refMangleLl)
    $requiredSyms = @(
        "_Z8free_addii", "_Z12trailing_mulii", "_Z6tpl_idIiET_S0_",
        "_ZN7Counter3setEi", "_ZN7CounterC2Ei", "_ZN7CounterD2Ev",
        "_ZNK7Counter3getEv", "_ZNK7Counter5twiceEv",
        "_ZNK4Base5valueEv", "_ZNK7Derived5valueEv",
        "_ZN4Vec2plES_", "_ZN4Vec2eqES_",
        "_ZN3BoxIiE3getEv", "_Z8box_take3BoxIiE", "_Z10other_take5OtherIiE",
        "_Z8box_givei", "_Z9wrap_take4WrapI3BoxIiEE"
    )
    foreach ($sym in $requiredSyms) {
        if ($vynMSyms -notcontains $sym) { Add-Problem ("Vyn IR missing mangled symbol " + $sym) }
        if ($refMSyms -notcontains $sym) { Add-Problem ("clang reference IR missing symbol " + $sym) }
    }
    # The accepted subset differences must be exactly these.
    $clangOnlyAllowed = @(
        "_ZN4BaseC2Ev", "_ZN7DerivedC2Ev", "_ZN7Counter4takeIiEEiT_"
    )
    $vynOnlyAllowed = @(
        "_ZN7CounterC2Ev", "_ZN7Counter4takeIiEET_S1_"
    )
    foreach ($sym in $refMSyms) {
        if ($vynMSyms -notcontains $sym -and $clangOnlyAllowed -notcontains $sym) {
            Add-Problem ("unexpected clang-only mangled symbol: " + $sym)
        }
    }
    foreach ($sym in $vynMSyms) {
        if ($refMSyms -notcontains $sym -and $vynOnlyAllowed -notcontains $sym) {
            Add-Problem ("unexpected Vyn-only mangled symbol: " + $sym)
        }
    }
    if ($vynMSyms -notcontains "_ZN7Counter4takeIiEET_S1_" -or
        $refMSyms -notcontains "_ZN7Counter4takeIiEEiT_") {
        Add-Problem "accepted member-template mangling pair changed; update the gate/documentation deliberately"
    }
    $vynMangleText = ((Read-Lines $vynMangleLl) -join "`n")
    if ($vynMangleText -match '@"?\?') {
        Add-Problem "Vyn linux IR still contains an MSVC-style '?' mangled symbol"
    }

    # =====================================================================
    # 3. Linux C++ interop (vector + Itanium vtable/thunk dispatch)
    # =====================================================================
    $stdDir = Join-Path $repo "std"
    $interopDir = Join-Path $runDir "interop"
    New-Item -ItemType Directory -Force -Path $interopDir | Out-Null
    foreach ($m in @("alloc", "arena", "vector")) {
        $src = Join-Path $stdDir ($m + ".vyn")
        $obj = Join-Path $interopDir ($m + ".o")
        $r = Invoke-Exe $driverPath @(
            "--platform", "linux-x64", "-I", $interopDir, "-I", $stdDir,
            $src, "-c", "-o", $obj
        )
        if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $obj -PathType Leaf)) {
            Fail ("linux std module compile failed (" + $m + ", exit " + $r.Exit + "): " + $r.Text)
        }
    }
    $rtObj = Join-Path $interopDir "rt.o"
    $r = Invoke-Exe $driverPath @(
        "--platform", "linux-x64", "-I", $stdDir,
        (Join-Path $stdDir "rt.vyn"), "-c", "-o", $rtObj
    )
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $rtObj -PathType Leaf)) {
        Fail ("linux runtime compile failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $vynObj = Join-Path $interopDir "vyn_interop.o"
    $r = Invoke-Exe $driverPath @(
        "--platform", "linux-x64", "-I", $interopDir, "-I", $stdDir,
        (Resolve-Path -LiteralPath $VynInterop).Path, "-c", "-o", $vynObj
    )
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $vynObj -PathType Leaf)) {
        Fail ("Vyn interop fixture compile failed (exit " + $r.Exit + "): " + $r.Text)
    }

    $wslCppSrc = Convert-ToWslPath (Resolve-Path -LiteralPath $CppInterop).Path
    $wslCppObj = Convert-ToWslPath (Join-Path $interopDir "cpp_interop.o")
    $wslExe = Convert-ToWslPath (Join-Path $interopDir "interop")
    $wslObjs = @(
        (Convert-ToWslPath $vynObj),
        (Convert-ToWslPath (Join-Path $interopDir "alloc.o")),
        (Convert-ToWslPath (Join-Path $interopDir "arena.o")),
        (Convert-ToWslPath (Join-Path $interopDir "vector.o")),
        (Convert-ToWslPath $rtObj)
    )
    $lc = $LinuxClang
    $cmd = $lc + " -std=c++17 -Wno-invalid-offsetof -c " + (ShQuote $wslCppSrc) +
           " -o " + (ShQuote $wslCppObj) + " && " +
           $lc + " -no-pie " + (ShQuote $wslCppObj) + " " +
           (($wslObjs | ForEach-Object { ShQuote $_ }) -join " ") +
           " -lm -o " + (ShQuote $wslExe) + " && " + (ShQuote $wslExe)
    $run = Invoke-Exe $wslPath @("--exec", "bash", "-lc", $cmd)
    if ($run.Exit -ne 0) {
        Write-Output ("FAILED: Linux interop build/run exited " + $run.Exit + ":")
        Write-Output $run.Text
        exit 1
    }
    $wantText = Normalize ([System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $Expected).Path, [System.Text.Encoding]::UTF8))
    $gotText = Normalize $run.Text
    $wantArr = @($wantText -split "`n")
    $gotArr = @($gotText -split "`n")
    $mismatch = 0
    for ($i = 0; $i -lt [Math]::Max($wantArr.Count, $gotArr.Count); $i++) {
        $a = if ($i -lt $wantArr.Count) { $wantArr[$i] } else { "<missing>" }
        $b = if ($i -lt $gotArr.Count) { $gotArr[$i] } else { "<missing>" }
        if ($a -ne $b) {
            $mismatch++
            if ($mismatch -le $MaxReport) {
                Add-Problem ("interop output line " + ($i + 1) + ": expected=" + $a + " actual=" + $b)
            }
        }
    }

    if ($problems.Count -ne 0) {
        Write-Output ("o6b_m3: FAILED  problems=" + $problems.Count)
        $shown = 0
        foreach ($p in $problems) {
            if ($shown -ge $MaxReport) {
                Write-Output ("  ... " + ($problems.Count - $shown) + " more")
                break
            }
            Write-Output ("  " + $p)
            $shown++
        }
        exit 1
    }

    Write-Output ("o6b_m3: PASS  layout_constants=" + $refConst.Count +
                  " structs=" + @($refDefs.Keys | Where-Object { $_ -notlike '*.base' }).Count +
                  " globals=" + $vynGlobals.Count +
                  " thunks=" + $vynThunks.Count +
                  " mangle=" + $requiredSyms.Count +
                  " interop_lines=" + $wantArr.Count +
                  " triple=x86_64-unknown-linux-gnu")
    exit 0
}
finally {
    if (Test-Path -LiteralPath $runDir) {
        Remove-Item -LiteralPath $runDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
