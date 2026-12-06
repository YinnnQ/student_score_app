<#
.SYNOPSIS
    学生成绩管理系统 · 课程设计报告截图采集。

.DESCRIPTION
    用截图专用入口 lib/capture_main.dart 构建一个临时 Windows 程序，
    按固定脚本跑完 24 个界面（21 张浅色 + 3 张深色）并导出 PNG，
    最后校验张数与尺寸是否一致（应为 2848×1722）。

    为什么单独构建：生产入口 lib/main.dart 不允许进入截图模式，
    否则交付包会出现“打开后自动演示、几十秒后退出”的事故。

.PARAMETER OutDir
    截图输出目录，默认 <ProjectRoot>/report_assets/shots。

.PARAMETER ProjectRoot
    Flutter 工程根目录，默认本脚本上一级目录。

.EXAMPLE
    pwsh -File tools/capture_report.ps1
#>
[CmdletBinding()]
param(
    [string]$ProjectRoot,
    [string]$OutDir
)

$ErrorActionPreference = 'Stop'

# 默认工程根目录 = 本脚本所在 tools 目录的上一级。
if (-not $ProjectRoot) { $ProjectRoot = Split-Path -Parent (Split-Path -Parent $PSCommandPath) }

function Write-Step($text) { Write-Host "`n=== $text ===" -ForegroundColor Cyan }
function Write-Ok($text) { Write-Host "  [OK]   $text" -ForegroundColor Green }

# StrictMode 下对 $null 取 .Source 会抛异常，这里先判空。
$flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
$flutter = if ($flutterCmd) { $flutterCmd.Source } else { $null }
if (-not $flutter) {
    foreach ($candidate in @('D:\software\flutter\bin\flutter.bat', "$env:LOCALAPPDATA\flutter\bin\flutter.bat")) {
        if (Test-Path -LiteralPath $candidate) { $flutter = $candidate; break }
    }
}
if (-not $flutter) { throw '未找到 flutter。' }

if (-not $OutDir) { $OutDir = Join-Path $ProjectRoot 'report_assets\shots' }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
Get-ChildItem -LiteralPath $OutDir -File -ErrorAction SilentlyContinue | Remove-Item -Force

# 中文路径下 MSBuild 会失败，统一搬到 ASCII 临时目录构建。
$buildRoot = $ProjectRoot
$isAscii = $ProjectRoot -match '^[\x00-\x7F]+$'
if (-not $isAscii) {
    $buildRoot = Join-Path (Join-Path (Split-Path -Qualifier $ProjectRoot) 'ss_build') ('shot_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    Write-Host "  路径含非 ASCII 字符，复制到 $buildRoot 构建（不要在 %TEMP% 下构建，MSBuild 会告警且易卡住）" -ForegroundColor Yellow
    New-Item -ItemType Directory -Force -Path $buildRoot | Out-Null
    robocopy $ProjectRoot $buildRoot /E /XD build .dart_tool dist report_assets /NFL /NDL /NJH /NJS /NP | Out-Null
}

try {
    Push-Location $buildRoot
    Write-Step '构建截图专用程序'
    $shotDirForDart = $OutDir.Replace('\', '/')
    # 构建输出写文件而不是管道：管道下的 MSBuild 子进程会阻塞。
    $buildLog = Join-Path $buildRoot 'capture_build.log'
    & $flutter build windows --release -t lib/capture_main.dart "--dart-define=SHOT_DIR=$shotDirForDart" *> $buildLog
    if ($LASTEXITCODE -ne 0) {
        Get-Content -LiteralPath $buildLog -Tail 20
        throw "截图程序构建失败，完整日志：$buildLog"
    }

    $exe = Join-Path $buildRoot 'build\windows\x64\runner\Release\student_score_app.exe'
    Write-Step '运行采集'
    $proc = Start-Process -FilePath $exe -WorkingDirectory (Split-Path -Parent $exe) -PassThru
    $waited = 0
    while (-not $proc.HasExited -and $waited -lt 180) {
        Start-Sleep -Seconds 3
        $waited += 3
    }
    if (-not $proc.HasExited) {
        Stop-Process -Id $proc.Id -Force
        throw "采集超时（180s），请查看 $OutDir\_capture_log.txt"
    }
    Write-Ok "采集进程退出，耗时约 ${waited}s"

    Write-Step '校验产物'
    $shots = @(Get-ChildItem -LiteralPath $OutDir -Filter *.png)
    Write-Host "  截图张数：$($shots.Count)"
    if ($shots.Count -lt 24) { throw "截图张数不足（期望 24，实际 $($shots.Count)）" }

    Add-Type -AssemblyName System.Drawing
    $dims = @()
    foreach ($shot in $shots) {
        $img = [System.Drawing.Image]::FromFile($shot.FullName)
        $dims += ("{0}x{1}" -f $img.Width, $img.Height)
        $img.Dispose()
    }
    $uniqueDims = @($dims | Sort-Object -Unique)
    if ($uniqueDims.Count -ne 1) { throw "截图尺寸不一致：$($uniqueDims -join ', ')" }
    Write-Ok "尺寸统一：$($uniqueDims[0])"
    Write-Ok "输出目录：$OutDir"
}
finally {
    Pop-Location -ErrorAction SilentlyContinue
    if (-not $isAscii -and (Test-Path -LiteralPath $buildRoot)) {
        Remove-Item -LiteralPath $buildRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "`n截图采集完成。" -ForegroundColor Green
