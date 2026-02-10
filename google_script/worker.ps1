param()

$Hostname = $env:COMPUTERNAME
$Timestamp = Get-Date

$Adapters = Get-NetAdapter | Where-Object { $_.Status -eq 'Up' }

$Results = foreach ($Adapter in $Adapters) {

    $Stats = Get-NetAdapterStatistics -Name $Adapter.Name

    $IP = (Get-NetIPAddress -InterfaceIndex $Adapter.InterfaceIndex `
          -AddressFamily IPv4 -ErrorAction SilentlyContinue |
          Select-Object -First 1 -ExpandProperty IPAddress)

    [PSCustomObject]@{
        Timestamp            = $Timestamp
        Hostname             = $Hostname
        AdapterName          = $Adapter.Name
        InterfaceDescription = $Adapter.InterfaceDescription
        IPAddress            = $IP
        BytesSent            = $Stats.SentBytes
        BytesReceived        = $Stats.ReceivedBytes
    }
}

return $Results
