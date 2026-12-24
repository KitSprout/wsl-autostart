# WSL autostart

**English** | [繁體中文](README.zh-TW.md)

WSL starts with Windows, before anyone signs in, and stays up. If something closes it, it is back within 15 minutes. No password is stored.

## How it works

| Part | What it does | Without it |
| --- | --- | --- |
| `instanceIdleTimeout=-1` in `.wslconfig` | WSL never stops for being idle | it stops about 15 seconds after the last use, services included |
| `guiApplications=false` in `.wslconfig` | turns Linux windows off | when WSL starts without a sign-in, its display part [crashes about every 100 seconds](https://github.com/microsoft/WSL/issues/41110) |
| a scheduled task, at startup and every 15 minutes | runs `/bin/true` in the distribution, which starts WSL | nothing starts until you open WSL yourself |

The task uses the S4U logon type: it runs as you, without you being signed in and without a stored password.

## Set up

You need Windows 11, WSL 2.5.7 or later (`wsl --version`) and an account that is an administrator.

1. Put `wsl-autostart.ps1` on the PC. Open PowerShell **as administrator** in its folder.
2. Install. The name comes from `wsl -l -v`; without `-Distro` it is `Ubuntu`.

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\wsl-autostart.ps1 -Action Install -Distro Ubuntu
   ```

   If a `.wslconfig` exists without the two settings, the script changes nothing and tells you what to add.
3. Save your work in WSL, then apply the settings: `wsl --shutdown`
4. If services of your Linux user must run, once in WSL: `sudo loginctl enable-linger $USER`
5. Restart Windows and **do not sign in**. After a few minutes, reach a service in WSL from another device.
6. Sign in and check. `Last result` is 0, and WSL started soon after Windows.

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\wsl-autostart.ps1
   ```

### By hand, without the script

Write [`wslconfig.example`](wslconfig.example) to `%UserProfile%\.wslconfig`, run `wsl --shutdown`, then as administrator:

```powershell
$a = New-ScheduledTaskAction -Execute 'C:\Program Files\WSL\wsl.exe' -Argument '-d Ubuntu --exec /bin/true'
$t = (New-ScheduledTaskTrigger -AtStartup),
     (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 15))
$p = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType S4U
Register-ScheduledTask 'WSL keep running' -Action $a -Trigger $t -Principal $p -Force
```

## Use

| To | Run as administrator |
| --- | --- |
| stop WSL for a while | `Disable-ScheduledTask 'WSL keep running'; wsl --shutdown` |
| go on again | `Enable-ScheduledTask 'WSL keep running'; Start-ScheduledTask 'WSL keep running'` |
| remove it | `powershell -ExecutionPolicy Bypass -File .\wsl-autostart.ps1 -Action Remove`, then delete the two settings from `.wslconfig` |

## Before you install

- **Administrator rights.** If your account is an administrator, treat every program in this WSL as [having those rights on Windows](https://github.com/WakaTaira/tegata/issues/12), AI agents included.
- **Saved sign-ins.** Such a task may make Windows lose saved sign-ins, in browsers for example. [Two](https://blog.lhotka.net/2026/10/08/Remote-Control-Server-Password-Logon) [people](https://github.com/ai-timon/timon/pull/480) reported it; the cause is not proven. If it happens, remove the task before you sign in anywhere again.
- **Updates.** From WSL 3.1 on, a WSL that is always up [does not update itself](https://github.com/microsoft/WSL/pull/42293). Run `wsl --update` now and then.

## Tested

2026-12-24, Windows 11 (build 26300), WSL 3.0.5, Ubuntu, with the commands under "By hand": WSL started 21 seconds after Windows, and a phone reached it before anyone signed in. The script has so far only run against simulated Windows commands.
