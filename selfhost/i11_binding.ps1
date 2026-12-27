# selfhost/i11_binding.ps1 - I11: two-way C++ binding gate.
#
# Compiles and runs selfhost/abi/i11_binding_vyn.vyn and
# selfhost/abi/i11_binding_cpp.cpp with every required toolchain:
#
#   * win64-clang++ : Vyn object + clang++ (-target x86_64-pc-windows-msvc)
#   * win64-msvc    : Vyn object + cl.exe + link.exe
#   * linux-clang++ : Vyn --platform linux-x64 object + WSL clang++
#   * linux-g++     : Vyn --platform linux-x64 object + WSL g++
#
# The fixture exercises: Vyn calling C++ free/member/ctor/dtor and struct
# by-value; C++ calling Vyn's mangled free function (?host_step@@YA_K_K@Z on
# Win64, _Z9host_stepm on Linux), value struct, ctor/dtor/member, vtable
# dispatch and RTTI.  No hand-written thunk or C shim is involved.
#
# Symbol checks with llvm-nm verify both directions before running:
# the Vyn object defines host_step and references cpp_step, and each C++
# object references host_step and defines cpp_step.
#
# Nothing writes to the repository; all output lives in a private temp dir.
#
# Usage (from the repository root):
#   pwsh -NoProfile -File selfhost/i11_binding.ps1 -Driver <stage1>yn_selfhost.exe
#   ... -Clang D:\Cpp\Clang\bin\clang++.exe -TempRoot <dir>
#   ... -MsvcCl cl.exe -MsvcLink link.exe -WslDistro Debian

param(
    [Parameter(Mandatory=$true)][string]$Driver,
    [string]$Clang = "clang++",
    [string]$LlvmNm = "",
    [string]$MsvcCl = "cl.exe",
    [string]$MsvcLink = "link.exe",
    [string]$WslDistro = "",
    [string]$LinuxClang = "clang++",
    [string]$LinuxGxx = "g++",
    [string]$TempRoot = ""
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

function Fail([string]$msg) {
    Write-Output ("FAILED: " + $msg)
    exit 1
}

$repo = Split-Path $PSScriptRoot -Parent
Set-Location $repo

$vynFixture = Join-Path $repo "selfhost/abi/i11_binding_vyn.vyn"
$cppFixture = Join-Path $repo "selfhost/abi/i11_binding_cpp.cpp"
$expectedPath = Join-Path $repo "selfhost/abi/i11_binding_expected.txt"
$rtSrc = Join-Path $repo "std/rt.vyn"

foreach ($p in @($vynFixture, $cppFixture, $expectedPath, $rtSrc)) {
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { Fail ("fixture not found: " + $p) }
}
if (-not (Test-Path -LiteralPath $Driver -PathType Leaf)) { Fail ("driver not found: " + $Driver) }
$driverPath = (Resolve-Path -LiteralPath $Driver).Path

function Resolve-App([string]$Name, [string]$What) {
    $cmd = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($null -eq $cmd) { Fail ($What + " not found: " + $Name) }
    return $cmd.Source
}

$clangPath = Resolve-App $Clang "clang++"
$clPath = Resolve-App $MsvcCl "MSVC cl.exe"
$linkPath = Resolve-App $MsvcLink "MSVC link.exe"
$wslPath = Resolve-App "wsl.exe" "wsl.exe"

$nmPath = $LlvmNm
if ($nmPath -eq "") {
    $cand = Join-Path (Split-Path $clangPath -Parent) "llvm-nm.exe"
    if (Test-Path -LiteralPath $cand -PathType Leaf) {
        $nmPath = $cand
    } else {
        $nmPath = Resolve-App "llvm-nm" "llvm-nm"
    }
} else {
    $nmPath = Resolve-App $nmPath "llvm-nm"
}

$tempBase = $TempRoot
if ($tempBase -eq "") { $tempBase = [System.IO.Path]::GetTempPath() }
New-Item -ItemType Directory -Force -Path $tempBase | Out-Null
$runDir = Join-Path $tempBase ("i11_binding_" + [System.Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $runDir | Out-Null

function Invoke-Exe([string]$Exe, [string[]]$Argv) {
    $ErrorActionPreference = "Continue"
    $out = & $Exe @Argv 2>&1
    $rc = $LASTEXITCODE
    $ErrorActionPreference = "Stop"
    $lines = @($out | ForEach-Object { "$_" })
    return @{ Exit = $rc; Text = ($lines -join [Environment]::NewLine) }
}

function Normalize([string]$Text) {
    if ($null -eq $Text) { return "" }
    $t = $Text.Replace([string][char]13, "")
    return $t.TrimEnd([char]10)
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

$wantText = Normalize ([System.IO.File]::ReadAllText($expectedPath, [System.Text.Encoding]::UTF8))

function Assert-Output([string]$Label, [string]$GotText) {
    $g = Normalize $GotText
    if ($g -eq $wantText) { return }
    $w = @($wantText.Split([char]10))
    $a = @($g.Split([char]10))
    $n = [Math]::Max($w.Count, $a.Count)
    $bad = 0
    for ($i = 0; $i -lt $n; $i++) {
        $x = if ($i -lt $w.Count) { $w[$i] } else { "<missing>" }
        $y = if ($i -lt $a.Count) { $a[$i] } else { "<missing>" }
        if ($x -ne $y) {
            $bad++
            if ($bad -le 10) {
                Write-Output ("  " + $Label + " line " + ($i + 1) + " expected: " + $x)
                Write-Output ("  " + $Label + " line " + ($i + 1) + " actual:   " + $y)
            }
        }
    }
    Fail ($Label + " output mismatch (" + $bad + " lines)")
}

function Get-Nm([string]$Obj) {
    $r = Invoke-Exe $nmPath @($Obj)
    if ($r.Exit -ne 0) { Fail ("llvm-nm failed on " + $Obj + ": " + $r.Text) }
    return ($r.Text.Replace([string][char]13, ""))
}

function Require-Symbol([string]$NmText, [string]$Kind, [string]$Sym, [string]$What) {
    $pat = "(?m)^\s*(?:[0-9A-Fa-f]+\s+)?" + $Kind + "\s+" + [regex]::Escape($Sym) + "\s*$"
    if ($NmText -notmatch $pat) {
        Fail ("missing expected symbol (" + $What + "): " + $Kind + " " + $Sym)
    }
}

try {
    # Copy the Vyn fixture into the run directory so its generated module
    # interface never lands in the repository.
    $vynSrc = Join-Path $runDir "i11_binding_vyn.vyn"
    Copy-Item -LiteralPath $vynFixture -Destination $vynSrc

    # --- Win64 Vyn object + runtime -------------------------------------------
    $vynWin = Join-Path $runDir "i11_vyn_win.obj"
    $r = Invoke-Exe $driverPath @($vynSrc, "-c", "-o", $vynWin, "--target", "msvc")
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $vynWin -PathType Leaf)) {
        Fail ("Vyn Win64 fixture compile failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $rtWin = Join-Path $runDir "i11_rt_win.obj"
    $r = Invoke-Exe $driverPath @($rtSrc, "-c", "-o", $rtWin, "--target", "msvc")
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $rtWin -PathType Leaf)) {
        Fail ("Win64 runtime compile failed (exit " + $r.Exit + "): " + $r.Text)
    }

    $nmVynWin = Get-Nm $vynWin
    Require-Symbol $nmVynWin "T" "?host_step@@YA_K_K@Z" "Vyn Win64 definition"
    Require-Symbol $nmVynWin "U" "?cpp_step@@YA_J_J@Z" "Vyn Win64 call to C++"

    # --- Win64 clang++ -------------------------------------------------------
    $cppClang = Join-Path $runDir "cpp_win_clang.obj"
    $r = Invoke-Exe $clangPath @(
        "-target", "x86_64-pc-windows-msvc", "-std=c++17", "-c", $cppFixture, "-o", $cppClang
    )
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $cppClang -PathType Leaf)) {
        Fail ("clang++ Win64 compile failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $nmCpp = Get-Nm $cppClang
    Require-Symbol $nmCpp "U" "?host_step@@YA_K_K@Z" "clang++ Win64 call to Vyn"
    Require-Symbol $nmCpp "T" "?cpp_step@@YA_J_J@Z" "clang++ Win64 definition"
    $exeClang = Join-Path $runDir "i11_win_clang.exe"
    $r = Invoke-Exe $clangPath @(
        "-target", "x86_64-pc-windows-msvc", "-std=c++17",
        $cppClang, $vynWin, $rtWin, "-o", $exeClang
    )
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $exeClang -PathType Leaf)) {
        Fail ("clang++ Win64 link failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $r = Invoke-Exe $exeClang @()
    if ($r.Exit -ne 0) { Fail ("win64-clang++ executable exited " + $r.Exit + ": " + $r.Text) }
    Assert-Output "win64-clang++" $r.Text
    Write-Output "i11_binding win64-clang++: PASS"

    # --- Win64 MSVC cl.exe + link.exe ----------------------------------------
    $cppMsvc = Join-Path $runDir "cpp_win_msvc.obj"
    Push-Location $runDir
    try {
        $r = Invoke-Exe $clPath @(
            "/nologo", "/std:c++17", "/EHsc", "/GR", "/c", $cppFixture, ("/Fo:" + $cppMsvc)
        )
    } finally {
        Pop-Location
    }
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $cppMsvc -PathType Leaf)) {
        Fail ("MSVC cl.exe compile failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $nmCpp = Get-Nm $cppMsvc
    Require-Symbol $nmCpp "U" "?host_step@@YA_K_K@Z" "MSVC call to Vyn"
    Require-Symbol $nmCpp "T" "?cpp_step@@YA_J_J@Z" "MSVC definition"
    $exeMsvc = Join-Path $runDir "i11_win_msvc.exe"
    Push-Location $runDir
    try {
        $r = Invoke-Exe $linkPath @(
            "/nologo", ("/OUT:" + $exeMsvc), $cppMsvc, $vynWin, $rtWin
        )
    } finally {
        Pop-Location
    }
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $exeMsvc -PathType Leaf)) {
        Fail ("MSVC link.exe link failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $r = Invoke-Exe $exeMsvc @()
    if ($r.Exit -ne 0) { Fail ("win64-msvc executable exited " + $r.Exit + ": " + $r.Text) }
    Assert-Output "win64-msvc" $r.Text
    Write-Output "i11_binding win64-msvc: PASS"

    # --- Linux Vyn objects + WSL clang++ / g++ -------------------------------
    $vynLin = Join-Path $runDir "i11_vyn_lin.o"
    $r = Invoke-Exe $driverPath @("--platform", "linux-x64", $vynSrc, "-c", "-o", $vynLin)
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $vynLin -PathType Leaf)) {
        Fail ("Vyn Linux fixture compile failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $rtLin = Join-Path $runDir "i11_rt_lin.o"
    $r = Invoke-Exe $driverPath @("--platform", "linux-x64", $rtSrc, "-c", "-o", $rtLin)
    if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $rtLin -PathType Leaf)) {
        Fail ("Linux runtime compile failed (exit " + $r.Exit + "): " + $r.Text)
    }
    $nmVynLin = Get-Nm $vynLin
    Require-Symbol $nmVynLin "T" "_Z9host_stepm" "Vyn Linux definition"
    Require-Symbol $nmVynLin "U" "_Z8cpp_stepl" "Vyn Linux call to C++"

    $wslCppSrc = Convert-ToWslPath (Resolve-Path -LiteralPath $cppFixture).Path
    $wslVynObj = Convert-ToWslPath $vynLin
    $wslRtObj = Convert-ToWslPath $rtLin
    $wslPrefix = @("--exec", "bash", "-lc")
    if ($WslDistro -ne "") { $wslPrefix = @("-d", $WslDistro, "--exec", "bash", "-lc") }

    function Run-Linux-Compiler([string]$Tag, [string]$Compiler) {
        $obj = Join-Path $runDir ("cpp_lin_" + $Tag + ".o")
        $exe = Join-Path $runDir ("i11_lin_" + $Tag)
        $wslObj = Convert-ToWslPath $obj
        $wslExe = Convert-ToWslPath $exe
        $cmd = $Compiler + " -std=c++17 -c " + (ShQuote $wslCppSrc) +
               " -o " + (ShQuote $wslObj) + " && " +
               $Compiler + " -no-pie " + (ShQuote $wslObj) + " " +
               (ShQuote $wslVynObj) + " " + (ShQuote $wslRtObj) +
               " -lm -o " + (ShQuote $wslExe) + " && " + (ShQuote $wslExe)
        $r = Invoke-Exe $wslPath ($wslPrefix + @($cmd))
        if ($r.Exit -ne 0 -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) {
            Fail ("linux-" + $Tag + " compile/run failed (exit " + $r.Exit + "): " + $r.Text)
        }
        Assert-Output ("linux-" + $Tag) $r.Text
        $nm = Get-Nm $obj
        Require-Symbol $nm "U" "_Z9host_stepm" ("C++ (" + $Tag + ") call to Vyn")
        Require-Symbol $nm "T" "_Z8cpp_stepl" ("C++ (" + $Tag + ") definition")
        Write-Output ("i11_binding linux-" + $Tag + ": PASS")
    }

    Run-Linux-Compiler "clang++" $LinuxClang
    Run-Linux-Compiler "g++" $LinuxGxx

    Write-Output "i11_binding: PASS toolchains=win64-clang++,win64-msvc,linux-clang++,linux-g++"
    exit 0
}
finally {
    if (Test-Path -LiteralPath $runDir) {
        Remove-Item -LiteralPath $runDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
