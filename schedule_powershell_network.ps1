# ================================
# Configuration
# ================================
$CsvPath = "C:\Users\Soham Patil\OneDrive - TECHVITS SOLUTIONS PRIVATE LIMITED\Desktop\Network_adapter_script\network_stats_scheduler.csv"
# Create directory if not exists
$CsvDir = Split-Path $CsvPath
if (!(Test-Path $CsvDir)) {
    New-Item -ItemType Directory -Path $CsvDir | Out-Null
}

# Write CSV header if file does not exist
if (!(Test-Path $CsvPath)) {
    "Timestamp,Hostname,AdapterName,InterfaceDescription,IPAddress,BytesSent,BytesReceived" |
    Out-File -FilePath $CsvPath -Encoding UTF8
}

while ($true) {

    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $Hostname  = $env:COMPUTERNAME

    # Get active adapters (Up + has IP)
    $Adapters = Get-NetAdapter |
        Where-Object { $_.Status -eq "Up" }

    foreach ($Adapter in $Adapters) {

        # Get IP address
        $IP = Get-NetIPAddress -InterfaceIndex $Adapter.InterfaceIndex `
            -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Select-Object -First 1 -ExpandProperty IPAddress

        if ($IP) {

            # Get network statistics
            $Stats = Get-NetAdapterStatistics -Name $Adapter.Name

            $Data = [PSCustomObject]@{
                Timestamp            = $Timestamp
                Hostname             = $Hostname
                AdapterName          = $Adapter.Name
                InterfaceDescription = $Adapter.InterfaceDescription
                IPAddress            = $IP
                BytesSent            = $Stats.SentBytes
                BytesReceived        = $Stats.ReceivedBytes
            }

            # Append to CSV
            $Data | Export-Csv -Path $CsvPath -Append -NoTypeInformation
        }
    }

    # Wait for 1 minute
    Start-Sleep -Seconds 60
}

