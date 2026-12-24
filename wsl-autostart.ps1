#Requires -RunAsAdministrator
# Starts WSL with Windows, before anyone signs in, and again within 15 minutes if something closes it.
#   .\wsl-autostart.ps1              shows the state, changes nothing
#   .\wsl-autostart.ps1 -Action Install [-Distro NAME]
#   .\wsl-autostart.ps1 -Action Remove
param(
    [ValidateSet('Check', 'Install', 'Remove')] [string]$Action = 'Check',
    [string]$Distro = 'Ubuntu'
)
$ErrorActionPreference = 'Stop'
$env:WSL_UTF8 = '1'
$TaskName = 'WSL keep running'
$Wsl = "$env:ProgramFiles\WSL\wsl.exe"
$Config = "$env:USERPROFILE\.wslconfig"
$Settings = "[general]`r`ninstanceIdleTimeout=-1`r`n`r`n[wsl2]`r`nguiApplications=false"

function Test-Config {
    if (-not (Test-Path $Config)) { return $false }
    $text = Get-Content $Config -Raw
    $text -match '(?m)^\s*instanceIdleTimeout\s*=\s*-1\s*$' -and $text -match '(?m)^\s*guiApplications\s*=\s*false\s*$'
}

if ($Action -eq 'Install') {
    if (@(& $Wsl --list --quiet | ForEach-Object { "$_".Trim() }) -notcontains $Distro) {
        throw "No distribution named '$Distro'. See: wsl -l -v"
    }
    if (-not (Test-Path $Config)) {
        Set-Content $Config $Settings
        Write-Host "Created $Config. Save your work in WSL, then run: wsl --shutdown"
    }
    elseif (-not (Test-Config)) { throw "$Config exists. Add these lines to it, then run Install again:`n$Settings" }

    $a = New-ScheduledTaskAction -Execute $Wsl -Argument "-d $Distro --exec /bin/true"
    $t = (New-ScheduledTaskTrigger -AtStartup),
         (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 15))
    $p = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType S4U
    Register-ScheduledTask $TaskName -Action $a -Trigger $t -Principal $p -Force -ErrorAction Stop | Out-Null
    Write-Host "Task '$TaskName' is set up."
}
elseif ($Action -eq 'Remove') {
    Unregister-ScheduledTask $TaskName -Confirm:$false -ErrorAction Stop
    Write-Host "Task '$TaskName' removed. $Config is kept: delete its two settings by hand if you want the defaults back."
}
else {
    $task = Get-ScheduledTask $TaskName -ErrorAction SilentlyContinue
    $info = if ($task) { $task | Get-ScheduledTaskInfo }
    $running = @(& $Wsl --list --running --quiet | ForEach-Object { "$_".Trim() }) -contains $Distro
    $boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
    $start = if ($running) {
        $up = "$(& $Wsl -d $Distro --exec cat /proc/uptime)".Split(' ')[0]
        (Get-Date).AddSeconds(-[double]::Parse($up, [Globalization.CultureInfo]::InvariantCulture))
    }
    [pscustomobject]@{
        'Settings right'  = Test-Config
        'Task'            = if ($task) { "$($task.State)" } else { 'missing' }
        'Last run'        = $info.LastRunTime
        'Last result'     = $info.LastTaskResult   # 0 is good
        "$Distro running" = $running
        'Windows started' = $boot
        'WSL started'     = $start
    } | Format-List
}
