Add-Type -Path "C:\Program Files (x86)\PostgreSQL\Npgsql\bin\net451\Npgsql.dll"
$currentPATH = "C:\Users\Soham Patil\OneDrive - TECHVITS SOLUTIONS PRIVATE LIMITED\Desktop\Network_adapter_script\google_script"
$Computers = Get-Content $currentPATH\machines.txt
$Cred = Import-Clixml "$currentPATH\credentials.xml"

$ConnString = "Host=192.168.1.163;Username=postgres;Password=Pass@123;Database=schedule_task"

$ScriptBlock = {

    param()
    $Timestamp = Get-Date
    $Hostname = $env:COMPUTERNAME
    
    $Results = @()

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

while ($true) {
    $Timestamp = Get-Date
    $Jobs = Invoke-Command `
        -ComputerName $Computers `
        -Credential $Cred `
        -ScriptBlock $ScriptBlock `
        -AsJob `
        -ThrottleLimit 20   # IMPORTANT for 200 machines

    Wait-Job $Jobs

    foreach ($Job in $Jobs) {
        $Data = Receive-Job $Job

        foreach ($Row in $Data) {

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
            $Cmd.Parameters.AddWithValue("host", [string]$Row.Hostname) | Out-Null
            $Cmd.Parameters.AddWithValue("adp",  [string]$Row.AdapterName) | Out-Null
            $Cmd.Parameters.AddWithValue("desc", [string]$Row.InterfaceDescription) | Out-Null
            $Cmd.Parameters.AddWithValue("ip",   [string]$Row.IPAddress) | Out-Null
            $Cmd.Parameters.AddWithValue("sent", [Int64]$Row.BytesSent) | Out-Null
            $Cmd.Parameters.AddWithValue("recv", [Int64]$Row.BytesReceived) | Out-Null
            $Cmd.ExecuteNonQuery()
            $Conn.Close()

        }
    }

    Remove-Job $Jobs
    Start-Sleep -Seconds 60
}
