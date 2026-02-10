# ================================
# Configuration
# ================================

$BasePath = "C:\Users\Soham Patil\OneDrive - TECHVITS SOLUTIONS PRIVATE LIMITED\Desktop\Network_adapter_script\central_script"
$CredPath = "$BasePath\credentials.xml"
$MapPath  = "$BasePath\success_map.xml"

$Computers = Get-Content "$BasePath\machines.txt"

# PostgreSQL
Add-Type -Path "C:\Program Files (x86)\PostgreSQL\Npgsql\bin\net451\Npgsql.dll"
$ConnString = "Host=192.168.1.164;Database=schedule_task;Username=postgres;Password=Pass@123"

# ================================
# Load Credentials
# ================================

$Credentials = Import-Clixml $CredPath

$SuccessMap = @{}

if (Test-Path $MapPath) {
    try {
        $tmp = Import-Clixml $MapPath
        if ($tmp -is [hashtable]) {
            $SuccessMap = $tmp
        }
    }
    catch {
        Write-Warning "Corrupted success_map.xml detected, recreating"
        $SuccessMap = @{}
    }
}

# ================================
# Helper: Get Working Credential
# ================================

function Get-WorkingCredential {
    param ([string]$Computer)

    # Try cached credential first
    if ($SuccessMap.ContainsKey($Computer)) {

        $i = $SuccessMap[$Computer]

        if ($i -is [int] -and $i -ge 0 -and $i -lt $Credentials.Count) {

            if ($Credentials[$i] -is [PSCredential]) {
                try {
                    Invoke-Command -ComputerName $Computer `
                        -Credential $Credentials[$i] `
                        -ScriptBlock { hostname } `
                        -ErrorAction Stop
                    return $i
                } catch {}
            }
        }

        $SuccessMap.Remove($Computer)
    }

    # Try all credentials
    for ($i = 0; $i -lt $Credentials.Count; $i++) {

        if ($Credentials[$i] -isnot [PSCredential]) { continue }

        try {
            Invoke-Command -ComputerName $Computer `
                -Credential $Credentials[$i] `
                -ScriptBlock { hostname } `
                -ErrorAction Stop

            $SuccessMap[$Computer] = $i
            return $i
        }
        catch {}
    }

    return $null
}
# ================================
# Worker ScriptBlock
# ================================

$WorkerBlock = {
    param($Timestamp)

    $Hostname = $env:COMPUTERNAME

    Get-NetAdapter | Where-Object Status -eq "Up" | ForEach-Object {

        $Adapter = $_

        $IP = Get-NetIPAddress -InterfaceIndex $Adapter.InterfaceIndex `
            -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Select-Object -First 1 -ExpandProperty IPAddress

        if ($IP) {
            $Stats = Get-NetAdapterStatistics -Name $Adapter.Name

            [PSCustomObject]@{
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
}

# ================================
# Main Loop
# ================================

while ($true) {

    $Timestamp = Get-Date
    $Jobs = @()

    foreach ($Computer in $Computers) {

        $CredIndex = Get-WorkingCredential -Computer $Computer

        if ($null -eq $CredIndex) {
            Write-Warning "No valid credential for $Computer"
            continue
        }

        $CredObj = $Credentials[$CredIndex]

        if ($CredObj -isnot [PSCredential]) {
            Write-Warning "Invalid credential object for $Computer"
            continue
        }

        $Jobs += Invoke-Command `
            -ComputerName $Computer `
            -Credential $CredObj `
            -ScriptBlock $WorkerBlock `
            -ArgumentList $Timestamp `
            -AsJob `
            -ThrottleLimit 1
    }

    Wait-Job $Jobs

    foreach ($Job in $Jobs) {
        $Rows = Receive-Job $Job

        foreach ($Row in $Rows) {

            $Conn = New-Object Npgsql.NpgsqlConnection($ConnString)
            $Conn.Open()

            $Cmd = $Conn.CreateCommand()
            $Cmd.CommandText = @"
INSERT INTO network_traffic
(ts, hostname, adapter_name, interface_description, ip_address, bytes_sent, bytes_received)
VALUES
(@ts,@host,@adp,@desc,@ip,@sent,@recv)
"@

            $Cmd.Parameters.AddWithValue("ts",   $Row.Timestamp) | Out-Null
            $Cmd.Parameters.AddWithValue("host", $Row.Hostname) | Out-Null
            $Cmd.Parameters.AddWithValue("adp",  $Row.AdapterName) | Out-Null
            $Cmd.Parameters.AddWithValue("desc", $Row.InterfaceDescription) | Out-Null
            $Cmd.Parameters.AddWithValue("ip",   $Row.IPAddress) | Out-Null
            $Cmd.Parameters.AddWithValue("sent", [Int64]$Row.BytesSent) | Out-Null
            $Cmd.Parameters.AddWithValue("recv", [Int64]$Row.BytesReceived) | Out-Null

            $Cmd.ExecuteNonQuery()
            $Conn.Close()
        }
    }

    Remove-Job $Jobs

    $SuccessMap | Export-Clixml $MapPath
    Start-Sleep -Seconds 30
}
