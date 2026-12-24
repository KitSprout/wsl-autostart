# WSL autostart

**English** | [繁體中文](README.zh-TW.md)

WSL starts with Windows, before anyone signs in, and stays up. If something closes it, it is back within 15 minutes. One line to set up, no password stored.

## Set up

You need Windows 11, WSL 2.5.7 or later (`wsl --version`) and an administrator account. Read [Before you install](#before-you-install) first, and save your work in WSL: this restarts it.

**1.** Paste in PowerShell or Terminal, and allow the administrator prompt:

```powershell
irm https://raw.githubusercontent.com/KitSprout/wsl-autostart/main/install.ps1 | iex
```

It ends with a green `Done`. [install.ps1](install.ps1) keeps your other `.wslconfig` settings (the old file becomes `.wslconfig.bak`), sets up the task, lets services of your Linux user start without a sign-in, and tests the task. Running it again is safe.

**2.** Restart Windows and do not sign in. After a few minutes, reach a service in WSL from another device.

That is all. It starts your default distribution, the one marked `*` in `wsl -l -v`; `wsl --set-default NAME` changes it.

## Use

| To | Paste as administrator |
| --- | --- |
| check: `LastTaskResult` 0, distribution `Running` | `Get-ScheduledTaskInfo 'WSL keep running'; wsl -l -v` |
| stop WSL for a while | `Disable-ScheduledTask 'WSL keep running'; wsl --shutdown` |
| go on again | `Enable-ScheduledTask 'WSL keep running'; Start-ScheduledTask 'WSL keep running'` |
| remove, then delete the two settings from `.wslconfig` | `Unregister-ScheduledTask 'WSL keep running' -Confirm:$false; notepad "$env:USERPROFILE\.wslconfig"` |

## How it works

| Part | Without it |
| --- | --- |
| `instanceIdleTimeout=-1`: WSL never stops for being idle | it stops about 15 seconds after the last use, services included |
| `guiApplications=false`: no Linux windows | started without a sign-in, their display part [crashes about every 100 seconds](https://github.com/microsoft/WSL/issues/41110) |
| a scheduled task, at startup and every 15 minutes, on battery too, runs `/bin/true` in WSL | nothing starts until you open WSL yourself |

The task's S4U logon type runs it as you, without you being signed in and without a stored password.

## Before you install

- **Administrator rights.** Treat every program in this WSL as [having administrator rights on Windows](https://github.com/WakaTaira/tegata/issues/12), AI agents included.
- **Saved sign-ins.** Such a task may make Windows lose saved sign-ins, in browsers for example. [Two](https://blog.lhotka.net/2026/10/08/Remote-Control-Server-Password-Logon) [people](https://github.com/ai-timon/timon/pull/480) reported it; the cause is not proven. If it happens, remove the task before you sign in anywhere again.
- **Updates.** From WSL 3.1 on, a WSL that is always up [does not update itself](https://github.com/microsoft/WSL/pull/42293). Run `wsl --update` now and then.

## Tested

2026-12-24, Windows 11 (build 26300), WSL 3.0.5, Ubuntu: WSL started 21 seconds after Windows, and a phone reached it before anyone signed in. That run was set up by hand, with the same settings and task apart from `-d Ubuntu` and the battery and time limits. `install.ps1` was tested in Windows PowerShell 5.1 with its changes to Windows simulated; it has not yet done a real installation.
