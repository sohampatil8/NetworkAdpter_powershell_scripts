Add-Type -Path "C:\Program Files (x86)\PostgreSQL\Npgsql\bin\net451\Npgsql.dll"

$currentPATH = "C:\Users\Soham Patil\OneDrive - TECHVITS SOLUTIONS PRIVATE LIMITED\Desktop\Network_adapter_script\central_script2.0"

$Computers = Get-Content "$currentPATH\machines.txt"
$AllCreds  = Import-Clixml "$currentPATH\credentials.xml"

$SuccessCredFile = "$currentPATH\successful_creds.xml"

if (Test-Path $SuccessCredFile) {
    $SuccessfulCreds = Import-Clixml $SuccessCredFile
} else {
    $SuccessfulCreds = @{}
}

$ConnString = "Host=192.168.1.164;Username=postgres;Password=Pass@123;Database=schedule_task"

# =========================
# Remote Script
# =========================
$ScriptBlock = {
    $Timestamp = Get-Date
    $Hostname  = $env:COMPUTERNAME
    $Results   = @()

    Get-NetAdapter | Where-Object Status -eq "Up" | ForEach-Object {
        $Adapter = $_

        $IP = Get-NetIPAddress `
            -InterfaceIndex $Adapter.InterfaceIndex `
            -AddressFamily IPv4 `
            -ErrorAction SilentlyContinue |
            Select-Object -First 1 -ExpandProperty IPAddress

        if ($IP) {
            $Stats = Get-NetAdapterStatistics -Name $Adapter.Name

            $Results += [PSCustomObject]@{
                Timestamp            = $Timestamp
                Hostname             = $Hostname
                AdapterName          = $Adapter.Name
                InterfaceDescription = $Adapter.InterfaceDescription
                IPAddress            = $IP
                BytesSent            = [Int64]$Stats.SentBytes
                BytesReceived        = [Int64]$Stats.ReceivedBytes
            }
        }
    }
    return $Results
}

# =========================
# MAIN LOOP
# =========================
while ($true) {

    foreach ($Computer in $Computers) {

        $UsedCredential = $null
        $CredSource     = $null
        $CredUser       = $null
        $ResultData     = $null

        # Try cached credential FIRST
        if ($SuccessfulCreds.ContainsKey($Computer)) {
            try {
                $ResultData = Invoke-Command `
                    -ComputerName $Computer `
                    -Credential $SuccessfulCreds[$Computer] `
                    -ScriptBlock $ScriptBlock `
                    -ErrorAction Stop

                $UsedCredential = $SuccessfulCreds[$Computer]
                $CredSource     = "SUCCESS_CACHE from successful_creds.xml"
                $CredUser       = $UsedCredential.UserName
                Write-Host $CredSource
                Write-Host $Computer : $CredUser
            } catch {
                Write-Warning "Cached credential failed for $Computer"
                $SuccessfulCreds.Remove($Computer)
            }
        }

        # Try all credentials if needed
        if (-not $ResultData) {
            foreach ($Cred in $AllCreds) {
                try {
                    $ResultData = Invoke-Command `
                        -ComputerName $Computer `
                        -Credential $Cred `
                        -ScriptBlock $ScriptBlock `
                        -ErrorAction Stop

                    # Save successful credential
                    $SuccessfulCreds[$Computer] = $Cred
                    #$UsedCredential = $Cred
                    $CredSource = "MASTER_LIST from credentials.xml"
                    $CredUser   = $Cred.UserName
                    Write-Host $CredSource
                    Write-Host $Computer : $CredUser
                    break
                } catch {
                    continue
                }
            }
        }

        if (-not $ResultData) {
            Write-Warning "All credentials failed for $Computer"
            continue
        }

        # =========================
        # INSERT INTO POSTGRES
        # =========================
        foreach ($Row in $ResultData) {

            $Conn = New-Object Npgsql.NpgsqlConnection($ConnString)
            $Conn.Open()

            $Cmd = $Conn.CreateCommand()
            $Cmd.CommandText = @"
INSERT INTO network_traffic
(ts, hostname, adapter_name, interface_description, ip_address, bytes_sent, bytes_received)
VALUES
(@ts, @host, @adp, @desc, @ip, @sent, @recv)
"@

            $Cmd.Parameters.AddWithValue("ts",   [DateTime]$Row.Timestamp) | Out-Null
            $Cmd.Parameters.AddWithValue("host", $Row.Hostname) | Out-Null
            $Cmd.Parameters.AddWithValue("adp",  $Row.AdapterName) | Out-Null
            $Cmd.Parameters.AddWithValue("desc", $Row.InterfaceDescription) | Out-Null
            $Cmd.Parameters.AddWithValue("ip",   $Row.IPAddress) | Out-Null
            $Cmd.Parameters.AddWithValue("sent", $Row.BytesSent) | Out-Null
            $Cmd.Parameters.AddWithValue("recv", $Row.BytesReceived) | Out-Null

            $Cmd.ExecuteNonQuery()
            $Conn.Close()
        }
    }

    # Save credential cache
    $SuccessfulCreds | Export-Clixml $SuccessCredFile

    Start-Sleep -Seconds 60
}
