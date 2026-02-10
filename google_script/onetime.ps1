$currentPATH = "C:\Users\Soham Patil\OneDrive - TECHVITS SOLUTIONS PRIVATE LIMITED\Desktop\Network_adapter_script\google_script"

if (!(Test-Path $currentPATH)) {
    New-Item -ItemType Directory -Path $currentPATH | Out-Null
}

$Cred = Get-Credential
$Cred | Export-Clixml "$currentPATH\credentials.xml"
