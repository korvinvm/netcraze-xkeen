# restore-happ.ps1 — вернуть happ как было (служба в автозапуске, адаптер включён)
# Метрики адаптеров при этом НЕ меняются: телефон USB остаётся главным физическим путём.

$ErrorActionPreference = "Continue"

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$pr = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell -Verb RunAs -Wait -ArgumentList @(
        "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $PSCommandPath)
    exit
}

Start-Transcript -Path (Join-Path $PSScriptRoot "restore-happ.log") -Force | Out-Null

Set-Service -Name HappService -StartupType Automatic
foreach ($a in (Get-NetAdapter | Where-Object { $_.Name -like "*happ*" })) {
    if ($a.Status -ne "Up") { Enable-NetAdapter -Name $a.Name -Confirm:$false; "happ: включён адаптер $($a.Name)" }
}
Start-Service -Name HappService
Start-Sleep -Seconds 4
Start-Process -FilePath (Join-Path $env:LOCALAPPDATA "Happ\Happ.exe") -ErrorAction SilentlyContinue
Start-Sleep -Seconds 12

"== состояние"
Get-Service HappService | Select-Object Name, Status, StartType | Format-Table -AutoSize | Out-String
Get-NetRoute -DestinationPrefix "0.0.0.0/0" | Sort-Object RouteMetric |
    Select-Object InterfaceIndex, InterfaceAlias, NextHop, RouteMetric | Format-Table -AutoSize | Out-String

Stop-Transcript | Out-Null
