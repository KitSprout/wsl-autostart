# Starts WSL with Windows, before anyone signs in, and keeps it up.
# Paste in PowerShell or Terminal; running it again is safe:
#   irm https://raw.githubusercontent.com/KitSprout/wsl-autostart/main/install.ps1 | iex

function Set-IniValue([string]$Text, [string]$Section, [string]$Key, [string]$Value) {
    # Sets one key and leaves every other line as it is.
    $lines = [Collections.Generic.List[string]]@($Text -split "\r?\n")
    while ($lines.Count -and -not $lines[$lines.Count - 1].Trim()) { $lines.RemoveAt($lines.Count - 1) }
    $current = ''; $insertAt = -1; $found = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        # The first line may begin with a byte order mark.
        if ($lines[$i] -match '^[\s\uFEFF\u00EF\u00BB\u00BF]*\[\s*([^\]]+?)\s*\]') {
            $current = $Matches[1]
            if ($current -eq $Section -and $insertAt -lt 0) { $insertAt = $i + 1 }
        }
        elseif ($current -eq $Section -and $lines[$i] -match "^\s*$Key\s*=") {
            $lines[$i] = "$Key=$Value"; $found = $true
        }
    }
    if (-not $found) {
        if ($insertAt -ge 0) { $lines.Insert($insertAt, "$Key=$Value") }
        else {
            if ($lines.Count) { $lines.Add('') }
            $lines.Add("[$Section]"); $lines.Add("$Key=$Value")
        }
    }
    ($lines -join "`r`n") + "`r`n"
}

function Install-WslAutostart {
    $ErrorActionPreference = 'Stop'
    $env:WSL_UTF8 = '1'
    $url = 'https://raw.githubusercontent.com/KitSprout/wsl-autostart/main/install.ps1'
    $task = 'WSL keep running'
    $wsl = "$env:ProgramFiles\WSL\wsl.exe"
    $config = "$env:USERPROFILE\.wslconfig"

    # Administrator rights: ask for them in a new window when they are missing.
    $me = [Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not ([Security.Principal.WindowsPrincipal]$me).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Host 'Administrator rights are needed. Going on in a new window.'
        Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile', '-NoExit', '-Command', "irm $url | iex"
        return
    }
    $signedIn = (Get-CimInstance Win32_ComputerSystem).UserName
    if ($signedIn -and $signedIn -ne $me.Name) {
        throw "This window runs as $($me.Name), but $signedIn is signed in. WSL belongs to one account: that account must be an administrator."
    }

    # WSL and its default distribution
    if (-not (Test-Path $wsl)) { throw 'WSL is missing or too old. Run: wsl --install (or wsl --update), then try again.' }
    $version = if ("$(& $wsl --version)" -match '\d+\.\d+\.\d+') { [version]$Matches[0] }
    if (-not $version -or $version -lt [version]'2.5.7') { throw "WSL 2.5.7 or later is needed, this is '$version'. Run: wsl --update" }
    $lxss = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss'
    $default = (Get-ItemProperty $lxss -ErrorAction SilentlyContinue).DefaultDistribution
    $distro = if ($default) { (Get-ItemProperty "$lxss\$default").DistributionName }
    if (-not $distro) { throw 'No Linux distribution. Run: wsl --install' }
    if ($distro -like 'docker-desktop*') { throw 'The default distribution belongs to Docker. Choose yours: wsl --set-default NAME' }
    Write-Host "WSL $version, distribution $distro"

    # .wslconfig: only the two settings change, whatever its encoding
    $old = ''; $encoding = [Text.Encoding]::GetEncoding(28591)
    if (Test-Path $config) {
        $bytes = [IO.File]::ReadAllBytes($config)
        if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) { $encoding = [Text.Encoding]::Unicode }
        $old = $encoding.GetString($bytes)
    }
    $new = Set-IniValue $old 'general' 'instanceIdleTimeout' '-1'
    $new = Set-IniValue $new 'wsl2' 'guiApplications' 'false'
    $changed = ($new -replace '\s+$') -ne ($old -replace "\r?\n", "`r`n" -replace '\s+$')
    if ($changed) {
        if ($old) { Copy-Item $config "$config.bak" -Force; Write-Host "Kept the old settings in $config.bak" }
        [IO.File]::WriteAllBytes($config, $encoding.GetBytes($new))
        Write-Host "Wrote $config"
    }

    # The task: at startup and every 15 minutes, on battery too. A run that hangs ends after 10 minutes.
    $a = New-ScheduledTaskAction -Execute $wsl -Argument '--exec /bin/true'
    $t = (New-ScheduledTaskTrigger -AtStartup),
         (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 15))
    $p = New-ScheduledTaskPrincipal -UserId $me.Name -LogonType S4U
    $s = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
    Register-ScheduledTask $task -Action $a -Trigger $t -Principal $p -Settings $s -Force | Out-Null
    Write-Host "Set up the task '$task'"

    # Services of the Linux user start without a sign-in too.
    $user = "$(& $wsl --exec id -un)".Trim()
    if ($user -and $user -ne 'root') {
        & $wsl --user root --exec loginctl enable-linger $user
        if ($LASTEXITCODE) { Write-Warning "Services of the Linux user $user will not start by themselves (no systemd?). WSL itself will." }
    }

    if ($changed) {
        Write-Warning 'WSL restarts in 10 seconds. Ctrl+C stops that; the settings then apply after the next restart.'
        Start-Sleep 10
        & $wsl --shutdown
    }

    # Does the task really start WSL?
    $before = Get-Date
    Start-ScheduledTask $task
    do {
        Start-Sleep 2
        $result = (Get-ScheduledTaskInfo $task).LastTaskResult
        $busy = (Get-ScheduledTask $task).State -ne 'Ready' -or $result -in 267009, 267011   # running, not run yet
    } while ($busy -and ((Get-Date) - $before).TotalSeconds -lt 120)
    $running = @(& $wsl --list --running --quiet | ForEach-Object { "$_".Trim() }) -contains $distro
    if ($busy -or $result -ne 0 -or -not $running) {
        throw "The task is set up, but its test run failed (result $result, $distro running: $running)."
    }
    Write-Host "Done: $distro is running and will start with Windows, before anyone signs in." -ForegroundColor Green
}

Install-WslAutostart
