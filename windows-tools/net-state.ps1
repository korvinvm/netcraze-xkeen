[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
$OutputEncoding = [Console]::OutputEncoding

"=== ADAPTERS ==="
Get-NetAdapter | Sort-Object ifIndex | Format-Table -AutoSize ifIndex,Name,InterfaceDescription,Status,LinkSpeed,MacAddress

"=== IP CONFIG ==="
Get-NetIPConfiguration | ForEach-Object {
  "{0} | idx={1} | ip={2} | gw={3} | dns={4}" -f $_.InterfaceAlias, $_.InterfaceIndex,
    (($_.IPv4Address.IPAddress) -join ','), (($_.IPv4DefaultGateway.NextHop) -join ','),
    (($_.DNSServer | Where-Object {$_.AddressFamily -eq 2}).ServerAddresses -join ',')
}

"=== DEFAULT ROUTES ==="
Get-NetRoute -DestinationPrefix '0.0.0.0/0' | Sort-Object RouteMetric | Format-Table -AutoSize ifIndex,InterfaceAlias,NextHop,RouteMetric,InterfaceMetric

"=== IP INTERFACES (metric) ==="
Get-NetIPInterface -AddressFamily IPv4 | Sort-Object InterfaceMetric | Format-Table -AutoSize ifIndex,InterfaceAlias,InterfaceMetric,Dhcp,ConnectionState

"=== HAPP ==="
Get-Service HappService -ErrorAction SilentlyContinue | Format-Table -AutoSize Name,Status,StartType
Get-Process -Name happ,happd,*happ* -ErrorAction SilentlyContinue | Format-Table -AutoSize Id,ProcessName,StartTime
