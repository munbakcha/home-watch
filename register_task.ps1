# Registers the Windows Task Scheduler job "home-watch" (Windows version of launchd/com.home-watch.plist).
# Runs auto_update.bat daily at 09:00 / 12:00 / 15:00 / 17:30 / 21:00 without a console window.
# Also registers "home-watch-catchup": 3 minutes after logon, starts home-watch once if the last collection
# is more than 3 hours old (slots are skipped while nobody is logged on, e.g. after an unexpected reboot).
#   Re-register (after editing times):  powershell -ExecutionPolicy Bypass -File register_task.ps1
#   Run now:                             Start-ScheduledTask -TaskName home-watch
#   Remove:                              Unregister-ScheduledTask -TaskName home-watch -Confirm:$false
#   Remove catch-up only:                Unregister-ScheduledTask -TaskName home-watch-catchup -Confirm:$false
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$bat  = Join-Path $root 'auto_update.bat'

$action = New-ScheduledTaskAction -Execute "$env:WINDIR\System32\conhost.exe" `
    -Argument "--headless cmd.exe /d /c `"$bat`"" -WorkingDirectory $root

$triggers = '09:00', '12:00', '15:00', '17:30', '21:00' | ForEach-Object {
    New-ScheduledTaskTrigger -Daily -At $_
}

# StartWhenAvailable: run a missed slot once the PC is back on.
# ExecutionTimeLimit 2h45m: backstop only. The real 2h30m watchdog is homewatch.watchdog (called from
#   auto_update.bat), because stopping the task kills only conhost and leaves python/Chrome running.
# MultipleInstances IgnoreNew: never start a second run while one is still going.
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable `
    -ExecutionTimeLimit (New-TimeSpan -Hours 2 -Minutes 45) -MultipleInstances IgnoreNew `
    -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask -TaskName 'home-watch' -Action $action -Trigger $triggers -Settings $settings `
    -Description 'home-watch: collect Naver listings and rebuild docs\index.html, then commit and push (GitHub Pages)' `
    -Force | Out-Null

$catchAction = New-ScheduledTaskAction -Execute (Join-Path $root '.venv\Scripts\pythonw.exe') `
    -Argument '-m homewatch.catchup --wait 180' -WorkingDirectory $root
$catchTrigger = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
$catchSettings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 10) `
    -MultipleInstances IgnoreNew -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries

Register-ScheduledTask -TaskName 'home-watch-catchup' -Action $catchAction -Trigger $catchTrigger `
    -Settings $catchSettings -Description 'home-watch: after logon, run home-watch if the last collection is over 3 hours old' `
    -Force | Out-Null

'home-watch', 'home-watch-catchup' | ForEach-Object { Get-ScheduledTask -TaskName $_ } |
    Get-ScheduledTaskInfo | Select-Object TaskName, NextRunTime | Format-List
