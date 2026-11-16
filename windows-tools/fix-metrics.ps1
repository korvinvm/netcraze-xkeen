# fix-metrics.ps1 — правило пользователя: если подключена раздача с телефона по USB,
# интернет идёт через неё. Метрики: телефон 10, кабель в роутер 30, Wi-Fi 50.
# happ НЕ трогает. Запускается при входе в систему (задача NETCRAZE-USB-PRIORITY),
# чтобы правку не сбивали обновления драйверов и happ.

$ErrorActionPreference = "SilentlyContinue"

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$pr = New-Object Security.Principal.WindowsPrincipal($id)
$elevated = $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

function Set-Phone($metric) {
    foreach ($a in (Get-NetAdapter | Where-Object { $_.InterfaceDescription -like "*SAMSUNG*" -or $_.InterfaceDescription -like "*Remote NDIS*" })) {
        Set-NetIPInterface -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -AutomaticMetric Disabled -InterfaceMetric $metric
    }
}
function Set-Wired($metric) {
    foreach ($a in (Get-NetAdapter -Physical | Where-Object { $_.InterfaceDescription -like "*Realtek*" -or $_.InterfaceDescription -like "*GbE*" })) {
        Set-NetIPInterface -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -AutomaticMetric Disabled -InterfaceMetric $metric
    }
}
function Set-Wifi($metric) {
    foreach ($a in (Get-NetAdapter -Physical | Where-Object { $_.InterfaceDescription -like "*Wireless*" -or $_.InterfaceDescription -like "*Wi-Fi*" })) {
        Set-NetIPInterface -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -AutomaticMetric Disabled -InterfaceMetric $metric
    }
}

if (-not $elevated) {
    Start-Process powershell -Verb RunAs -WindowStyle Hidden -Wait -ArgumentList @(
        "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $PSCommandPath)
    exit
}

Set-Phone 10
Set-Wired 30
Set-Wifi  50

# отчёт в файл рядом со скриптом (перезаписывается)
$log = Join-Path $PSScriptRoot "fix-metrics.log"
$out = @()
$out += "=== $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ==="
$out += (Get-NetIPInterface -AddressFamily IPv4 | Sort-Object InterfaceMetric |
         Select-Object ifIndex, InterfaceAlias, InterfaceMetric, AutomaticMetric |
         Format-Table -AutoSize | Out-String)
$out += (Get-NetRoute -DestinationPrefix "0.0.0.0/0" | Sort-Object RouteMetric |
         Select-Object InterfaceAlias, NextHop, RouteMetric | Format-Table -AutoSize | Out-String)
$out | Set-Content -Path $log -Encoding UTF8

# === регистрация задачи при входе (один раз) ===
$taskName = "NETCRAZE-USB-PRIORITY"
if (-not (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue)) {
    $action  = New-ScheduledTaskAction -Execute "powershell.exe" `
               -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$PSCommandPath`""
    $trigger = New-ScheduledTaskTrigger -AtLogOn
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable
    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings `
        -Description "USB-телефон = главный маршрут: метрики 10/30/50. happ не трогает." -Force | Out-Null
    "задача $taskName зарегистрирована"
}
