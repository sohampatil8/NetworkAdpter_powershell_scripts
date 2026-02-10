$Creds = @()
do {
    $Creds += Get-Credential
    $More = Read-Host "Add another credential? (y/n)"
} while ($More -eq 'y')

$Creds | Export-Clixml "C:\Users\Soham Patil\OneDrive - TECHVITS SOLUTIONS PRIVATE LIMITED\Desktop\Network_adapter_script\central_script2.0\credentials.xml"
