$CURRENTDIR = "C:\Users\Soham Patil\OneDrive - TECHVITS SOLUTIONS PRIVATE LIMITED\Desktop\Network_adapter_script"

# Dot-source only PowerShell scripts
. "$CURRENTDIR\central_creds.ps1"
. "$CURRENTDIR\central_ReadCreds.ps1"

# ================================
# Configuration
# ================================
$Computers = @(
    "192.168.1.162",
    "192.168.1.243"
)

$CsvPath = "$CURRENTDIR\central.csv"

# Create CSV header once
if (!(Test-Path $CsvPath)) {
    "Timestamp,Hostname,AdapterName,InterfaceDescription,IPAddress,BytesSent,BytesReceived" |
        Out-File -FilePath $CsvPath -Encoding UTF8
}

$frowcount = $global:obj.Count

while ($true) {

    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

    foreach ($Computer in $Computers) {

        Write-Host "Checking credentials for $Computer" -ForegroundColor Cyan
        $Cred = CheckCredentials -IPAdd $Computer -frowcount $frowcount

        if (!$Cred) {
            Write-Host "No valid credentials for $Computer — skipping" -ForegroundColor Yellow
            continue
        }

        Invoke-Command -ComputerName $Computer -Credential $Cred -ScriptBlock {

            $Hostname = $env:COMPUTERNAME
            $Results = @()

            Get-NetAdapter | Where-Object Status -eq "Up" | ForEach-Object {

                $Adapter = $_

                $IP = Get-NetIPAddress -InterfaceIndex $Adapter.InterfaceIndex `
                    -AddressFamily IPv4 -ErrorAction SilentlyContinue |
                    Select-Object -First 1 -ExpandProperty IPAddress

                if ($IP) {
                    $Stats = Get-NetAdapterStatistics -Name $Adapter.Name

                    $Results += [PSCustomObject]@{
                        Timestamp            = $using:Timestamp
                        Hostname             = $Hostname
                        AdapterName          = $Adapter.Name
                        InterfaceDescription = $Adapter.InterfaceDescription
                        IPAddress            = $IP
                        BytesSent            = $Stats.SentBytes
                        BytesReceived        = $Stats.ReceivedBytes
                    }
                }
            }

            return $Results
        } | Export-Csv -Path $CsvPath -Append -NoTypeInformation
    }

    Start-Sleep -Seconds 60
}
