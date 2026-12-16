#Requires -Version 5.1
<#
.SYNOPSIS
  GitHub Copilot 桌面程序 一键汉化脚本（离线、自包含）。
.DESCRIPTION
  自动检测本机 GitHub Copilot（github.exe），部署汉化启动器、补全字典与审计脚本，
  创建「GitHub Copilot 汉化」与「GitHub Copilot（原版）」快捷方式，不修改官方程序本体。
  复用启动器自带的外挂字典热换机制：zh-CN.js 放在启动器目录即优先于内嵌字典。
.PARAMETER AppPath
  手动指定 github.exe 完整路径；留空则自动检测。
.PARAMETER InstallDir
  安装目录，默认 %LOCALAPPDATA%\GitHubCopilotChinese。
.PARAMETER Action
  Install=安装/更新（默认）；Status=查看状态；Uninstall=卸载汉化并恢复快捷方式。
.PARAMETER NoLaunch
  安装完成后不自动启动。
.PARAMETER ForceClose
  直接关闭正在运行的 Copilot，不询问。
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Install-CopilotZh.ps1
  powershell -ExecutionPolicy Bypass -File .\Install-CopilotZh.ps1 -Action Status
  powershell -ExecutionPolicy Bypass -File .\Install-CopilotZh.ps1 -Action Uninstall
#>
[CmdletBinding()]
param(
    [string]$AppPath,
    [string]$InstallDir,
    [ValidateSet('Install', 'Status', 'Uninstall')]
    [string]$Action = 'Install',
    [switch]$NoLaunch,
    [switch]$ForceClose
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Script:Root = $PSScriptRoot
$Script:Payload = Join-Path $Script:Root 'payload'
$Script:InstallDir = if ($InstallDir) { [IO.Path]::GetFullPath($InstallDir) } else { Join-Path $env:LOCALAPPDATA 'GitHubCopilotChinese' }
$Script:Launcher = Join-Path $Script:InstallDir 'GitHubCopilotChinese.exe'
$Script:Dict = Join-Path $Script:InstallDir 'zh-CN.js'
$Script:Config = Join-Path $Script:InstallDir 'config.json'
$Script:State = Join-Path $Script:InstallDir 'install-state.json'
$Script:Desktop = [Environment]::GetFolderPath('Desktop')
$Script:Programs = [Environment]::GetFolderPath('Programs')
$Script:StartMenuDir = Join-Path $Script:Programs 'GitHub Copilot 汉化'
$Script:ZhDesktop = Join-Path $Script:Desktop 'GitHub Copilot 汉化.lnk'
$Script:ZhStart = Join-Path $Script:StartMenuDir 'GitHub Copilot 汉化.lnk'
$Script:OrigDesktop = Join-Path $Script:Desktop 'GitHub Copilot（原版）.lnk'
$Script:OrigStart = Join-Path $Script:StartMenuDir 'GitHub Copilot（原版）.lnk'
$Script:AuditLink = Join-Path $Script:StartMenuDir '检查遗漏汉化.lnk'
$Script:Wsh = New-Object -ComObject WScript.Shell

function Write-Title([string]$t) { Write-Host ''; Write-Host ('=' * 68) -ForegroundColor DarkCyan; Write-Host ('  ' + $t) -ForegroundColor Cyan; Write-Host ('=' * 68) -ForegroundColor DarkCyan }
function Write-Info([string]$t) { Write-Host ('[信息] ' + $t) -ForegroundColor Cyan }
function Write-Ok([string]$t) { Write-Host ('[完成] ' + $t) -ForegroundColor Green }
function Write-Warn([string]$t) { Write-Host ('[注意] ' + $t) -ForegroundColor Yellow }
function Read-YesNo([string]$q, [bool]$default = $true) {
    $hint = if ($default) { '[Y/n]' } else { '[y/N]' }
    $a = (Read-Host "$q $hint").Trim().ToLowerInvariant()
    if (-not $a) { return $default }
    return $a -in @('y', 'yes', '是', '1')
}

function Test-CopilotExe([string]$p) {
    return $p -and (Test-Path -LiteralPath $p -PathType Leaf) -and ([IO.Path]::GetFileName($p) -ieq 'github.exe')
}

function Get-CopilotCandidates {
    $list = [System.Collections.Generic.List[string]]::new()
    foreach ($proc in Get-Process github -ErrorAction SilentlyContinue) { try { if ($proc.Path) { $list.Add($proc.Path) } } catch { } }
    $probe = @(
        'D:\GitHub\GitHub Copilot\github.exe',
        'D:\GitHub Copilot\github.exe',
        (Join-Path $env:LOCALAPPDATA 'Programs\GitHub Copilot\github.exe'),
        (Join-Path $env:LOCALAPPDATA 'GitHub Copilot\github.exe'),
        (Join-Path $env:ProgramFiles 'GitHub Copilot\github.exe'),
        $(if (${env:ProgramFiles(x86)}) { Join-Path ${env:ProgramFiles(x86)} 'GitHub Copilot\github.exe' })
    )
    foreach ($p in $probe) { if ($p) { $list.Add($p) } }
    foreach ($root in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*')) {
        foreach ($entry in Get-ItemProperty $root -ErrorAction SilentlyContinue) {
            if ($entry.PSObject.Properties['DisplayName'] -and [string]$entry.DisplayName -notlike '*GitHub Copilot*') { continue }
            if ($entry.PSObject.Properties['InstallLocation'] -and $entry.InstallLocation) {
                $loc = ([string]$entry.InstallLocation).Trim().Trim('"'); if ($loc) { $list.Add((Join-Path $loc 'github.exe')) }
            }
        }
    }
    return @($list | ForEach-Object { try { [IO.Path]::GetFullPath($_) } catch { $_ } } | Where-Object { Test-CopilotExe $_ } | Sort-Object -Unique)
}

function Resolve-CopilotPath {
    param([string]$Requested)
    if ($Requested) {
        if (-not (Test-CopilotExe $Requested)) { throw "找不到 GitHub Copilot 主程序：$Requested" }
        return [IO.Path]::GetFullPath($Requested)
    }
    $cands = @(Get-CopilotCandidates)
    if ($cands.Count -eq 1) { return $cands[0] }
    if ($cands.Count -gt 1) {
        Write-Host '检测到多个 GitHub Copilot 安装：' -ForegroundColor Yellow
        for ($i = 0; $i -lt $cands.Count; $i++) { Write-Host "  $($i + 1). $($cands[$i])" }
        while ($true) {
            $c = (Read-Host '请选择编号').Trim()
            if ($c -match '^\d+$' -and [int]$c -ge 1 -and [int]$c -le $cands.Count) { return $cands[[int]$c - 1] }
            Write-Warn '编号无效。'
        }
    }
    throw '未能自动检测 GitHub Copilot，请用 -AppPath 指定 github.exe 完整路径。'
}

function New-Shortcut {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Target, [string]$Arguments = '', [string]$WorkingDirectory = '', [string]$IconLocation = '', [string]$Description = '')
    $parent = Split-Path -Parent $Path
    if ($parent) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
    $sc = $Script:Wsh.CreateShortcut($Path)
    $sc.TargetPath = $Target
    $sc.Arguments = $Arguments
    $sc.WorkingDirectory = if ($WorkingDirectory) { $WorkingDirectory } else { if ($parent) { $parent } else { Split-Path -Parent $Target } }
    if ($IconLocation) { $sc.IconLocation = $IconLocation }
    if ($Description) { $sc.Description = $Description }
    $sc.Save()
}

function Stop-CopilotRunning {
    $procs = @(Get-Process GitHubCopilotChinese, github -ErrorAction SilentlyContinue)
    if ($procs.Count -eq 0) { return }
    if ($ForceClose -or (Read-YesNo 'GitHub Copilot 正在运行，是否立即关闭以让新版完整生效？' $false)) {
        $procs | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
        Write-Info '已关闭 GitHub Copilot 相关进程。'
    } else {
        Write-Warn 'Copilot 仍在运行；新字典将在下次完全退出并重启后生效。'
    }
}

function Invoke-Install {
    Write-Title '安装 / 更新 GitHub Copilot 汉化'
    $copilot = Resolve-CopilotPath $AppPath
    Write-Info "GitHub Copilot：$copilot"

    $srcExe = Join-Path $Script:Payload 'GitHubCopilotChinese.exe'
    $srcDict = Join-Path $Script:Payload 'zh-CN.js'
    if (-not (Test-Path -LiteralPath $srcExe)) { throw "缺少启动器：$srcExe" }
    if (-not (Test-Path -LiteralPath $srcDict)) { throw "缺少字典：$srcDict" }

    Stop-CopilotRunning
    New-Item -ItemType Directory -Force -Path $Script:InstallDir | Out-Null

    Copy-Item -LiteralPath $srcExe -Destination $Script:Launcher -Force
    Copy-Item -LiteralPath $srcDict -Destination $Script:Dict -Force
    foreach ($extra in @('audit-ui.mjs', 'run-audit.ps1')) {
        $e = Join-Path $Script:Payload $extra
        if (Test-Path -LiteralPath $e) { Copy-Item -LiteralPath $e -Destination (Join-Path $Script:InstallDir $extra) -Force }
    }

    $config = [ordered]@{ appPath = $copilot; language = 'zh-CN'; captureUntranslated = $true; auditIntervalSeconds = 8 }
    $config | ConvertTo-Json | Set-Content -LiteralPath $Script:Config -Encoding UTF8

    New-Shortcut -Path $Script:ZhDesktop -Target $Script:Launcher -WorkingDirectory $Script:InstallDir -IconLocation "$copilot,0" -Description '以中文界面启动 GitHub Copilot'
    New-Shortcut -Path $Script:ZhStart -Target $Script:Launcher -WorkingDirectory $Script:InstallDir -IconLocation "$copilot,0" -Description '以中文界面启动 GitHub Copilot'
    New-Shortcut -Path $Script:OrigDesktop -Target $copilot -WorkingDirectory (Split-Path -Parent $copilot) -IconLocation "$copilot,0" -Description '不加载汉化，直接启动原版 GitHub Copilot'
    New-Shortcut -Path $Script:OrigStart -Target $copilot -WorkingDirectory (Split-Path -Parent $copilot) -IconLocation "$copilot,0" -Description '不加载汉化，直接启动原版 GitHub Copilot'
    $audit = Join-Path $Script:InstallDir 'run-audit.ps1'
    if (Test-Path -LiteralPath $audit) {
        New-Shortcut -Path $Script:AuditLink -Target 'powershell.exe' -Arguments "-NoProfile -ExecutionPolicy Bypass -File `"$audit`"" -WorkingDirectory $Script:InstallDir -IconLocation "$copilot,0" -Description '遍历主要界面并导出待汉化文案报告'
    }

    $state = [ordered]@{
        schemaVersion = 1
        installedAt = (Get-Date).ToString('o')
        launcherVersion = (Get-Item -LiteralPath $Script:Launcher).VersionInfo.ProductVersion
        appPath = $copilot
        desktopShortcut = $true
        startMenuShortcut = $true
        keepOriginalShortcut = $true
        replaceOriginalShortcuts = $false
        dictExternal = $true
    }
    $state | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $Script:State -Encoding UTF8

    Write-Ok "汉化启动器：$Script:Launcher"
    Write-Ok "外挂字典：$Script:Dict"
    Write-Ok '已创建「GitHub Copilot 汉化」与「GitHub Copilot（原版）」快捷方式'
    Write-Info '官方程序本体未被修改；卸载即可完全还原。'

    if (-not $NoLaunch) {
        if (@(Get-Process github -ErrorAction SilentlyContinue).Count -gt 0) {
            Write-Warn '原应用仍在运行，未重复启动；请完全退出后从汉化快捷方式打开。'
        } else {
            Start-Process -FilePath $Script:Launcher -WorkingDirectory $Script:InstallDir
            Write-Ok '已启动 GitHub Copilot 汉化。'
        }
    }
}

function Show-Status {
    Write-Title 'GitHub Copilot 汉化状态'
    $state = if (Test-Path -LiteralPath $Script:State) { Get-Content -LiteralPath $Script:State -Raw -Encoding UTF8 | ConvertFrom-Json } else { $null }
    Write-Host ('安装状态：' + $(if (Test-Path -LiteralPath $Script:Launcher) { '已安装' } else { '未安装' }))
    Write-Host ('汉化版本：' + $(if (Test-Path -LiteralPath $Script:Launcher) { (Get-Item $Script:Launcher).VersionInfo.ProductVersion } else { '-' }))
    Write-Host ('安装目录：' + $Script:InstallDir)
    Write-Host ('外挂字典：' + $(if (Test-Path -LiteralPath $Script:Dict) { '已就位' } else { '缺失' }))
    Write-Host ('Copilot 路径：' + $(if ($state -and $state.appPath) { $state.appPath } else { '-' }))
    Write-Host ('汉化快捷方式：' + $(if (Test-Path -LiteralPath $Script:ZhDesktop) { '有' } else { '无' }))
    Write-Host ('原版快捷方式：' + $(if (Test-Path -LiteralPath $Script:OrigDesktop) { '有' } else { '无' }))
    Write-Host ('正在运行：' + $(if (@(Get-Process github -ErrorAction SilentlyContinue).Count) { 'GitHub Copilot' } else { '否' }))
    $report = Join-Path $Script:InstallDir 'untranslated-report.txt'
    Write-Host ('审计报告：' + $(if (Test-Path -LiteralPath $report) { $report } else { '尚未生成' }))
}

function Invoke-Uninstall {
    Write-Title '卸载 GitHub Copilot 汉化'
    if (-not (Test-Path -LiteralPath $Script:InstallDir)) { Write-Info '未检测到汉化安装。'; return }
    if (-not (Read-YesNo '确认卸载汉化启动器、字典与快捷方式？（官方程序不受影响）' $true)) { return }
    Get-Process GitHubCopilotChinese -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    foreach ($p in @($Script:ZhDesktop, $Script:ZhStart, $Script:OrigDesktop, $Script:OrigStart, $Script:AuditLink)) {
        if ($p -and (Test-Path -LiteralPath $p)) { Remove-Item -LiteralPath $p -Force }
    }
    if (Test-Path -LiteralPath $Script:StartMenuDir) {
        $left = @(Get-ChildItem -LiteralPath $Script:StartMenuDir -Force -ErrorAction SilentlyContinue)
        if ($left.Count -eq 0) { Remove-Item -LiteralPath $Script:StartMenuDir -Force }
    }
    $resolved = [IO.Path]::GetFullPath($Script:InstallDir)
    $expected = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'GitHubCopilotChinese'))
    if ($resolved -ne $expected) { throw "拒绝删除非预期目录：$resolved" }
    Remove-Item -LiteralPath $resolved -Recurse -Force
    Write-Ok '汉化已卸载；GitHub Copilot 原始安装文件未被修改。'
}

switch ($Action) {
    'Install'   { Invoke-Install }
    'Status'    { Show-Status }
    'Uninstall' { Invoke-Uninstall }
}
