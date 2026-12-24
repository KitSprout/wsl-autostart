# WSL autostart

[English](README.md) | **繁體中文**

讓 WSL 跟著 Windows 啟動，不必登入，而且一直開著。被關掉時，15 分鐘內會自動恢復。一行指令就能設定，也不會儲存密碼。

## 設定

需要 Windows 11、WSL 2.5.7 以上（用 `wsl --version` 查看），以及系統管理員帳號。請先看[安裝前要知道](#安裝前要知道)，並儲存 WSL 裡的工作，因為 WSL 會重新啟動。

**1.** 在 PowerShell 或終端機貼上，並允許系統管理員權限：

```powershell
irm https://raw.githubusercontent.com/KitSprout/wsl-autostart/main/install.ps1 | iex
```

最後出現綠色的 `Done` 就是成功。[install.ps1](install.ps1) 會保留 `.wslconfig` 的其他設定（舊檔存成 `.wslconfig.bak`）、建立排程、讓 Linux 使用者的服務不必登入就能啟動，並測試排程。重複執行也沒問題。

**2.** 重新啟動 Windows，先不要登入。等幾分鐘，從其他裝置連線到 WSL 裡的服務。

這樣就完成了。啟動的是預設發行版，也就是 `wsl -l -v` 裡有 `*` 的那個，可用 `wsl --set-default 名稱` 更改。

## 日常使用

| 目的 | 以系統管理員身分貼上 |
| --- | --- |
| 檢查：`LastTaskResult` 是 0，發行版是 `Running` | `Get-ScheduledTaskInfo 'WSL keep running'; wsl -l -v` |
| 暫時停掉 WSL | `Disable-ScheduledTask 'WSL keep running'; wsl --shutdown` |
| 恢復 | `Enable-ScheduledTask 'WSL keep running'; Start-ScheduledTask 'WSL keep running'` |
| 移除，再從 `.wslconfig` 刪掉那兩項設定 | `Unregister-ScheduledTask 'WSL keep running' -Confirm:$false; notepad "$env:USERPROFILE\.wslconfig"` |

## 運作方式

| 項目 | 少了它 |
| --- | --- |
| `instanceIdleTimeout=-1`：WSL 不會因為閒置而停止 | 最後一次使用後約 15 秒就停，服務也一起停 |
| `guiApplications=false`：關閉 Linux 圖形程式 | 未登入就啟動時，圖形功能[約每 100 秒當掉一次](https://github.com/microsoft/WSL/issues/41110) |
| 排程工作：開機時和每 15 分鐘（用電池時也會），在 WSL 裡執行 `/bin/true` | 要等你自己打開 WSL 才會啟動 |

排程的 S4U 登入類型會以你的帳號執行，不需要登入，也不儲存密碼。

## 安裝前要知道

- **系統管理員權限**：請把這個 WSL 裡的所有程式（包括 AI 代理）都視為[擁有 Windows 系統管理員權限](https://github.com/WakaTaira/tegata/issues/12)。
- **已儲存的登入**：這類排程可能讓 Windows 弄丟已儲存的登入，例如瀏覽器的。有[兩個](https://blog.lhotka.net/2026/10/08/Remote-Control-Server-Password-Logon)[人](https://github.com/ai-timon/timon/pull/480)回報過，成因尚未證實。如果發生了，先移除排程，再重新登入各個網站。
- **更新**：WSL 3.1 起，一直開著的 WSL [不會自動更新](https://github.com/microsoft/WSL/pull/42293)，要偶爾執行 `wsl --update`。

## 測試狀況

2026-12-24，Windows 11（組建 26300）、WSL 3.0.5、Ubuntu：WSL 在 Windows 啟動 21 秒後啟動，還沒有人登入時，手機就連得上。那次是手動設定的，除了指定 `-d Ubuntu`，以及沒有電池和執行時間的設定，其餘相同。`install.ps1` 已在 Windows PowerShell 5.1 測試，但對 Windows 的更動是模擬的，還沒有真正安裝過。
