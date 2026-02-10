Function CheckCredentials {
 param (
        [string]$IPAdd,
        [int]$frowcount
    )  

    WriteToLogFile("Checking Various Credentials for Computer: $IPAdd")

    for ($i = 0; $i -lt $frowcount; $i++) {

        $fCCUserName = $global:obj[$i].UserName
        $MySecurePassword = ConvertTo-SecureString -AsPlainText $global:obj[$i].Password -Force
        $MySecureCredsList = New-Object System.Management.Automation.PSCredential (
            $fCCUserName, $MySecurePassword
        )

        try {
            Write-Host "Trying $IPAdd with $fCCUserName"

            $TestosInfo = Invoke-Command -ComputerName $IPAdd `
                -Credential $MySecureCredsList `
                -ScriptBlock {
                    (Get-WmiObject Win32_OperatingSystem).Caption
                } -ErrorAction Stop

            if ($TestosInfo) {
                Write-Host "Connected to $IPAdd using $fCCUserName" -ForegroundColor Green
                return $MySecureCredsList
            }
        }
        catch {
            Write-Host "Failed for $fCCUserName" -ForegroundColor Red
        }
    }

    return $null
}
