Add-Type -Path "C:\Program Files (x86)\PostgreSQL\Npgsql\bin\net451\Npgsql.dll"
$currentPATH = "C:\Users\Soham Patil\OneDrive - TECHVITS SOLUTIONS PRIVATE LIMITED\Desktop\Network_adapter_script\google_script"
$Computers = Get-Content $currentPATH\machines.txt
$Cred = Import-Clixml "$currentPATH\credentials.xml"

$ConnString = "Host=192.168.1.163;Username=postgres;Password=Pass@123;Database=schedule_task"

$ScriptBlock = {
    & "C:\Users\Soham Patil\OneDrive - TECHVITS SOLUTIONS PRIVATE LIMITED\Desktop\Network_adapter_script\google_script\worker.ps1"
}

while ($true) {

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
    Start-Sleep -Seconds 30
}
