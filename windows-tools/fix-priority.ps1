# fix-priority.ps1 — USB-телефон всегда главный маршрут, happ не перехватывает
# Правило пользователя: если подключена раздача с телефона по USB — весь интернет идёт через неё.
# Логика метрик (меньше = главнее): телефон 10, кабель в роутер 30, Wi-Fi 50.
# happ (strict_route + final:proxy) уводит ВСЁ в свой туннель с метрикой 0 и роняет сеть при
# включении Wi-Fi -> служба переводится в Manual и гасится. Вернуть: restore-happ.ps1

$ErrorActionPreference = "Stop"

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$pr = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell -Verb RunAs -Wait -ArgumentList @(
        "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $PSCommandPath)
    exit
}

Start-Transcript -Path (Join-Path $PSScriptRoot "fix-priority.log") -Force | Out-Null

function Show-State($title) {
    "== $title"
    Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue |
        Select-Object InterfaceIndex, InterfaceAlias, NextHop, RouteMetric |
        Format-Table -AutoSize | Out-String
    Get-NetIPInterface -AddressFamily IPv4 |
        Sort-Object InterfaceMetric |
        Select-Object InterfaceIndex, InterfaceAlias, InterfaceMetric, AutomaticMetric, Dhcp |
        Format-Table -AutoSize | Out-String
}

Show-State "ДО"

# --- 1. happ: не даём перехватывать маршруты ---
Set-Service -Name HappService -StartupType Manual
Stop-Service  -Name HappService -Force -ErrorAction SilentlyContinue
Stop-Process -Name Happ, happd -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2
foreach ($r in (Get-NetRoute -DestinationPrefix "0.0.0.0/0" | Where-Object { $_.InterfaceAlias -like "*happ*" })) {
    Remove-NetRoute -DestinationPrefix "0.0.0.0/0" -InterfaceIndex $r.InterfaceIndex -Confirm:$false
    "happ: удалён маршрут через $($r.InterfaceAlias)"
}
foreach ($a in (Get-NetAdapter | Where-Object { $_.Name -like "*happ*" -and $_.Status -eq "Up" })) {
    Disable-NetAdapter -Name $a.Name -Confirm:$false
    "happ: отключён адаптер $($a.Name)"
}

# --- 2. статические метрики ---
# телефон по USB (SAMSUNG Mobile USB Remote NDIS) -> 10
foreach ($a in (Get-NetAdapter | Where-Object { $_.InterfaceDescription -like "*SAMSUNG*" -or $_.InterfaceDescription -like "*Remote NDIS*" })) {
    Set-NetIPInterface -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -AutomaticMetric Disabled -InterfaceMetric 10
    "metric 10  <- $($a.Name) (телефон USB)"
}
# кабель в роутер (Realtek) -> 30
foreach ($a in (Get-NetAdapter -Physical | Where-Object { $_.InterfaceDescription -like "*Realtek*" -or $_.InterfaceDescription -like "*GbE*" -or $_.InterfaceDescription -like "*Ethernet Controller*" })) {
    Set-NetIPInterface -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -AutomaticMetric Disabled -InterfaceMetric 30
    "metric 30  <- $($a.Name) (кабель LAN)"
}
# Wi-Fi -> 50 (только для доступа к LAN роутера, не для выхода в интернет)
foreach ($a in (Get-NetAdapter -Physical | Where-Object { $_.InterfaceDescription -like "*Wireless*" -or $_.InterfaceDescription -like "*Wi-Fi*" })) {
    Set-NetIPInterface -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -AutomaticMetric Disabled -InterfaceMetric 50
    "metric 50  <- $($a.Name) (Wi-Fi)"
}
# виртуальные адаптеры подальше
foreach ($a in (Get-NetAdapter | Where-Object { $_.Name -like "Подключение по локальной сети*" })) {
    Set-NetIPInterface -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -AutomaticMetric Disabled -InterfaceMetric 60
    "metric 60  <- $($a.Name) (виртуальный)"
}
Set-NetIPInterface -InterfaceIndex 9 -AddressFamily IPv4 -AutomaticMetric Disabled -InterfaceMetric 65 -ErrorAction SilentlyContinue

Show-State "ПОСЛЕ"

Show-State "ГОТОВО"
Stop-Transcript | Out-Null
