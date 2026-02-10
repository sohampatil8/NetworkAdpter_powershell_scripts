# 1. Define the action (what to run)
$action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -NonInteractive -WindowStyle Hidden -File "C:\Users\Soham Patil\OneDrive - TECHVITS SOLUTIONS PRIVATE LIMITED\Desktop\Network_adapter_script\schedule_powershell_network.ps1"'

# 2. Define the trigger (when to run)
$trigger = New-ScheduledTaskTrigger -Daily -At '12:33 PM' # Example: daily at 3 AM

# 3. (Optional) Define settings and a principal (security context)
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable # Starts task if a missed run occurs
$principal = New-ScheduledTaskPrincipal -UserID "NT AUTHORITY\SYSTEM" -LogonType ServiceAccount -RunLevel Highest # Runs with system privileges

# 4. Register the scheduled task
Register-ScheduledTask `
    -TaskName "Run_My_Daily_Script" `
    -TaskPath "\NetworkAdapterTasks\" `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Principal $principal `
    -Force
