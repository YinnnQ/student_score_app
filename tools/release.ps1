<#
.SYNOPSIS
    学生成绩管理系统 · 一键构建与交付自检。

.DESCRIPTION
    依次执行 pub get → 测试 → Windows Release → Android Release，
    然后对产物做四项断言（都对应过真实翻车场景）：
      1. 产物里不能出现 capture start / capture finished（截图入口没混进交付包）；
      2. Windows 包必须带齐 5 个字重的 Manrope；
      3. 目录名不允许出现 `&&`、空格结尾等打包事故痕迹；
      4. APK 必须能用 apksigner 验签通过。
    最后把可交付的文件收集到 -OutDir。

    注意：Flutter 的 Windows 构建在**含中文的路径**下会因 MSBuild 编码问题报
    “Unable to read file: …app.dill”。脚本检测到非 ASCII 路径时会自动复制到
    系统盘下的英文目录（如 D:\ss_build）构建，再把产物取回来。

.PARAMETER ProjectRoot
    Flutter 工程根目录（含 pubspec.yaml）。默认是本脚本上一级目录。

.PARAMETER OutDir
    产物输出目录，默认 <ProjectRoot>/dist。

.PARAMETER SkipTests
    跳过 flutter test（仅调试构建用）。

.PARAMETER Zip
    额外把 Windows 包压缩成 zip 放到 OutDir。

.EXAMPLE
    pwsh -File tools/release.ps1
    pwsh -File tools/release.ps1 -SkipTests -Zip
#>
[CmdletBinding()]
param(
    [string]$ProjectRoot,
    [string]$OutDir,
    [switch]$SkipTests,
    [switch]$Zip
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# 默认工程根目录 = 本脚本所在 tools 目录的上一级。
# 注意：不用 $MyInvocation.MyCommand.Path，它在 param 默认值里于 Windows PowerShell 5.1 下为 null。
if (-not $ProjectRoot) { $ProjectRoot = Split-Path -Parent (Split-Path -Parent $PSCommandPath) }

function Write-Step($text) { Write-Host "`n=== $text ===" -ForegroundColor Cyan }
function Write-Ok($text) { Write-Host "  [OK]   $text" -ForegroundColor Green }
function Write-Fail($text) { Write-Host "  [FAIL] $text" -ForegroundColor Red }

# ---------- 定位 Flutter ----------
# StrictMode 下对 $null 取 .Source 会抛异常，这里先判空。
$flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
$flutter = if ($flutterCmd) { $flutterCmd.Source } else { $null }
if (-not $flutter) {
    foreach ($candidate in @('D:\software\flutter\bin\flutter.bat', "$env:LOCALAPPDATA\flutter\bin\flutter.bat")) {
        if (Test-Path -LiteralPath $candidate) { $flutter = $candidate; break }
    }
}
if (-not $flutter) { throw '未找到 flutter，可先把它加入 PATH，或修改本脚本的探测路径。' }

if (-not $OutDir) { $OutDir = Join-Path $ProjectRoot 'dist' }
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'

Write-Step '目标工程'
Write-Host "  project : $ProjectRoot"
Write-Host "  flutter : $flutter"
Write-Host "  out     : $OutDir"

# ---------- 非 ASCII 路径自动搬运 ----------
$buildRoot = $ProjectRoot
$isAscii = $ProjectRoot -match '^[\x00-\x7F]+$'
if (-not $isAscii) {
    $buildRoot = Join-Path (Join-Path (Split-Path -Qualifier $ProjectRoot) 'ss_build') ('rel_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    Write-Host "  路径含非 ASCII 字符，复制到 $buildRoot 构建（不要在 %TEMP% 下构建，MSBuild 会告警且易卡住）" -ForegroundColor Yellow
    New-Item -ItemType Directory -Force -Path $buildRoot | Out-Null
    robocopy $ProjectRoot $buildRoot /E /XD build .dart_tool dist /NFL /NDL /NJH /NJS /NP | Out-Null
}

try {
    Push-Location $buildRoot

    Write-Step '1/4 依赖解析'
    & $flutter pub get *> (Join-Path $buildRoot 'release_pub.log')
    if ($LASTEXITCODE -ne 0) { throw 'flutter pub get 失败' }
    Write-Ok '依赖已就绪'

    if (-not $SkipTests) {
        Write-Step '2/4 回归测试'
        $testLog = Join-Path $buildRoot 'release_test.log'
        & $flutter test *> $testLog
        if ($LASTEXITCODE -ne 0) { Get-Content -LiteralPath $testLog -Tail 20; throw 'flutter test 未全部通过' }
        Write-Ok '测试全部通过'
    } else {
        Write-Step '2/4 回归测试（已跳过）'
    }

    Write-Step '3/4 Windows Release'
    $winLog = Join-Path $buildRoot 'release_windows.log'
    & $flutter build windows --release *> $winLog
    if ($LASTEXITCODE -ne 0) { Get-Content -LiteralPath $winLog -Tail 20; throw 'Windows 构建失败' }
    $rel = Join-Path $buildRoot 'build\windows\x64\runner\Release'
    Write-Ok "构建完成：$rel"

    Write-Step '4/4 Android Release'
    $apkLog = Join-Path $buildRoot 'release_apk.log'
    & $flutter build apk --release *> $apkLog
    if ($LASTEXITCODE -ne 0) { Get-Content -LiteralPath $apkLog -Tail 20; throw 'Android 构建失败' }
    $apk = Join-Path $buildRoot 'build\app\outputs\flutter-apk\app-release.apk'
    Write-Ok "构建完成：$apk"

    # ---------- 断言 ----------
    Write-Step '交付自检'

    $needles = @('capture start', 'capture finished', 'CaptureApp')
    $leaks = @()
    foreach ($f in @((Join-Path $rel 'data\app.so'), (Join-Path $rel 'student_score_app.exe'))) {
        if (-not (Test-Path -LiteralPath $f)) { continue }
        $bytes = [System.IO.File]::ReadAllBytes($f)
        $text = [System.Text.Encoding]::ASCII.GetString($bytes)
        foreach ($n in $needles) { if ($text.Contains($n)) { $leaks += "$(Split-Path -Leaf $f): $n" } }
    }
    if ($leaks.Count -gt 0) { Write-Fail ('产物混入截图入口 → ' + ($leaks -join '; ')); throw 'capture 入口泄漏' }
    Write-Ok '产物不含 capture 入口字符串'

    $fontDir = Join-Path $rel 'data\flutter_assets\assets\fonts'
    $ttfCount = @(Get-ChildItem -LiteralPath $fontDir -Filter *.ttf -ErrorAction SilentlyContinue).Count
    if ($ttfCount -ne 5) { Write-Fail "Manrope 字重数量异常：$ttfCount（期望 5）"; throw '字体缺失' }
    Write-Ok "Manrope 字重齐备（$ttfCount 个）"

    $badDirs = @(Get-ChildItem -LiteralPath $rel -Recurse -Directory -ErrorAction SilentlyContinue |
                 Where-Object { $_.Name -match '&&' -or $_.Name -match '\s$' })
    if ($badDirs.Count -gt 0) { Write-Fail ('目录名异常：' + (($badDirs | ForEach-Object { $_.FullName }) -join '; ')); throw '目录名异常' }
    Write-Ok '目录名无打包事故痕迹'

    $apksigner = $null
    $sdk = $env:ANDROID_HOME
    if (-not $sdk) {
        $localProps = Join-Path $buildRoot 'android\local.properties'
        if (Test-Path -LiteralPath $localProps) {
            $line = (Get-Content -LiteralPath $localProps | Where-Object { $_ -match '^sdk\.dir=' } | Select-Object -First 1)
            if ($line) { $sdk = ($line -replace '^sdk\.dir=', '') -replace '\\\\', '\' }
        }
    }
    if ($sdk -and (Test-Path -LiteralPath (Join-Path $sdk 'build-tools'))) {
        $bt = Get-ChildItem -LiteralPath (Join-Path $sdk 'build-tools') -Directory |
              Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
        $candidate = Join-Path $bt.FullName 'apksigner.bat'
        if (Test-Path -LiteralPath $candidate) { $apksigner = $candidate }
    }
    if ($apksigner) {
        $out = & $apksigner verify $apk 2>&1
        if ($LASTEXITCODE -ne 0) { Write-Fail "APK 验签失败：$out"; throw 'APK 验签失败' }
        Write-Ok 'APK 验签通过'
    } else {
        Write-Host '  [SKIP] 未找到 apksigner，跳过验签' -ForegroundColor Yellow
    }

    # ---------- 收集产物 ----------
    Write-Step '收集产物'
    New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
    $winOut = Join-Path $OutDir 'windows\student_score_app'
    if (Test-Path -LiteralPath (Split-Path -Parent $winOut)) { Remove-Item -LiteralPath (Split-Path -Parent $winOut) -Recurse -Force }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $winOut) | Out-Null
    Copy-Item -LiteralPath $rel -Destination $winOut -Recurse -Force
    Copy-Item -LiteralPath $apk -Destination (Join-Path $OutDir 'app-release.apk') -Force
    Write-Ok "Windows 包 → $winOut"
    Write-Ok "APK       → $(Join-Path $OutDir 'app-release.apk')"

    if ($Zip) {
        $zipPath = Join-Path $OutDir 'student_score_app_windows.zip'
        if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
        Compress-Archive -Path $winOut -DestinationPath $zipPath
        Write-Ok "Windows zip → $zipPath"
    }
}
finally {
    Pop-Location -ErrorAction SilentlyContinue
    if (-not $isAscii -and (Test-Path -LiteralPath $buildRoot)) {
        Remove-Item -LiteralPath $buildRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "`n全部完成。" -ForegroundColor Green
