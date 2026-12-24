# WSL autostart

[English](README.md) | **繁體中文**

讓 WSL 跟著 Windows 啟動，不必登入，而且一直開著。被關掉時，15 分鐘內會自動恢復。不會儲存密碼。

## 運作方式

| 項目 | 作用 | 少了它 |
| --- | --- | --- |
| `.wslconfig` 的 `instanceIdleTimeout=-1` | WSL 不會因為閒置而停止 | 最後一次使用後約 15 秒就停，裡面的服務也一起停 |
| `.wslconfig` 的 `guiApplications=false` | 關閉 Linux 圖形程式 | 未登入就啟動時，圖形功能[約每 100 秒當掉一次](https://github.com/microsoft/WSL/issues/41110) |
| 排程工作：開機時，以及每 15 分鐘 | 在發行版裡執行 `/bin/true`，藉此啟動 WSL | 要等你自己打開 WSL 才會啟動 |

排程使用 S4U 登入類型：以你的帳號執行，不需要登入，也不儲存密碼。

## 設定步驟

需要 Windows 11、WSL 2.5.7 以上（用 `wsl --version` 查看），以及系統管理員帳號。

1. 把 `wsl-autostart.ps1` 放到電腦上，在它的資料夾**以系統管理員身分**開啟 PowerShell。
2. 安裝。名稱以 `wsl -l -v` 顯示的為準，不加 `-Distro` 就是 `Ubuntu`。

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\wsl-autostart.ps1 -Action Install -Distro Ubuntu
   ```

   如果已經有 `.wslconfig`，但缺少上面兩項設定，腳本不會更動任何東西，只會告訴你要加什麼。
3. 儲存 WSL 裡的工作，再執行 `wsl --shutdown` 讓設定生效。
4. 如果有 Linux 使用者層級的服務要執行，在 WSL 裡執行一次：`sudo loginctl enable-linger $USER`
5. 重新啟動 Windows，**先不要登入**。等幾分鐘，從其他裝置連線到 WSL 裡的服務。
6. 登入後檢查。`Last result` 應該是 0，WSL 的啟動時間應該緊接在 Windows 之後。

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\wsl-autostart.ps1
   ```

### 不用腳本，手動設定

把 [`wslconfig.example`](wslconfig.example) 的內容寫到 `%UserProfile%\.wslconfig`，執行 `wsl --shutdown`，再以系統管理員身分執行：

```powershell
$a = New-ScheduledTaskAction -Execute 'C:\Program Files\WSL\wsl.exe' -Argument '-d Ubuntu --exec /bin/true'
$t = (New-ScheduledTaskTrigger -AtStartup),
     (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 15))
$p = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType S4U
Register-ScheduledTask 'WSL keep running' -Action $a -Trigger $t -Principal $p -Force
```

## 日常使用

| 目的 | 以系統管理員身分執行 |
| --- | --- |
| 暫時停掉 WSL | `Disable-ScheduledTask 'WSL keep running'; wsl --shutdown` |
| 恢復 | `Enable-ScheduledTask 'WSL keep running'; Start-ScheduledTask 'WSL keep running'` |
| 移除 | `powershell -ExecutionPolicy Bypass -File .\wsl-autostart.ps1 -Action Remove`，再從 `.wslconfig` 刪掉那兩項設定 |

## 安裝前要知道

- **系統管理員權限**：如果你的帳號是系統管理員，請把這個 WSL 裡的所有程式（包括 AI 代理）都視為[擁有 Windows 系統管理員權限](https://github.com/WakaTaira/tegata/issues/12)。
- **已儲存的登入**：這類排程可能讓 Windows 弄丟已儲存的登入，例如瀏覽器的。有[兩個](https://blog.lhotka.net/2026/10/08/Remote-Control-Server-Password-Logon)[人](https://github.com/ai-timon/timon/pull/480)回報過，成因尚未證實。如果發生了，先移除排程，再重新登入各個網站。
- **更新**：WSL 3.1 起，一直開著的 WSL [不會自動更新](https://github.com/microsoft/WSL/pull/42293)，要偶爾執行 `wsl --update`。

## 測試狀況

2026-12-24，Windows 11（組建 26300）、WSL 3.0.5、Ubuntu，使用「手動設定」的指令：WSL 在 Windows 啟動 21 秒後啟動，還沒有人登入時，手機就連得上。腳本目前只用模擬的 Windows 指令測過。
