# AutoCopyOnSelect 選取就自動複製

用滑鼠左鍵拖曳選取文字（或雙擊選字）後，自動複製到剪貼簿，並在游標旁跳出「已複製」提示。Windows 10／11，需要 [AutoHotkey v2](https://www.autohotkey.com/)。

## 安裝

1. 按這一頁右上的 **Code → Download ZIP** 下載，解壓縮（檔案要放在同一個資料夾）。
2. 雙擊 **install.bat**。
   - 還沒裝 AutoHotkey v2 的話，會用 winget 自動下載安裝。
   - 過程中會問要不要開機自動啟動。
3. 裝好後程式在系統匣（螢幕右下角）待命，檔案放在 `%LOCALAPPDATA%\AutoCopyOnSelect\`。

更新：下載新版後再執行一次 `install.bat`。舊版會備份成 `AutoCopyOnSelect.ahk.bak`，自訂的快速鍵會保留。

移除：執行 `%LOCALAPPDATA%\AutoCopyOnSelect\uninstall.bat`。

## 使用

| 動作 | 效果 |
|---|---|
| 拖曳選取文字 | 自動複製，並跳出「✓ 已複製 N 字」 |
| 雙擊選字 | 同上 |
| Ctrl + Alt + S | 暫停／恢復 |
| Ctrl + Alt + I | 顯示目前視窗的程式名稱和類別（加規則時用） |
| Ctrl + Alt + Q | 結束程式 |
| 系統匣圖示按右鍵 | 暫停、視窗資訊、設定快速鍵、結束 |

## 自訂快速鍵

上面三組快速鍵是預設值，和別的程式衝突時可以改：

1. 在系統匣圖示上按右鍵 →「**設定快速鍵…**」。
2. 點一下要改的欄位，按下想用的組合鍵（要包含 Ctrl、Alt 或 Shift，或用 F1–F12）。
3. 按 Backspace 清空欄位 = 這一項不用快速鍵。
4. 按「儲存」，馬上生效，不用重新啟動。「恢復預設值」會填回上表的三組。

設定存在程式資料夾的 `settings.ini`：

```ini
[Hotkeys]
toggle=^!s
info=^!i
quit=^!q
```

寫法是 AutoHotkey 的按鍵記號：`^` = Ctrl、`!` = Alt、`+` = Shift、`#` = Win。設定視窗不能輸入 Win 鍵，要用 Win 鍵的組合請直接改這個檔案（例如 `toggle=#c`），改完重新啟動程式。

## 其他設定

用記事本開啟 `%LOCALAPPDATA%\AutoCopyOnSelect\AutoCopyOnSelect.ahk`，最上方有參數區：

| 參數 | 說明 | 預設 |
|---|---|---|
| `DRAG_THRESHOLD` | 位移超過幾像素才算選取 | 5 |
| `COPY_DELAY` | 放開滑鼠後延遲幾毫秒 | 60 |
| `ENABLE_DOUBLE_CLICK` | 雙擊是否也複製 | true |
| `TOAST_MS` | 提示顯示時間（毫秒） | 1000 |
| `SHOW_PREVIEW` | 提示是否顯示內容預覽 | true |
| `EXCLUDE_CLASSES` | 不觸發的視窗類別 | 檔案總管、桌面 |
| `APP_COPY_KEYS` | 特定程式用哪個複製鍵 | 見檔案內說明 |

改完存檔，在系統匣圖示按右鍵結束後重新執行。

## 它怎麼複製

- 放開滑鼠後，先看剪貼簿有沒有變：有些程式（PuTTY 這類）選取時就自己複製了，這時不送任何按鍵。
- 沒變的話送 Ctrl+C，不行再試 Ctrl+Insert。
- 終端機類程式（Windows Terminal、PCMan、mintty 等）依 `APP_COPY_KEYS` 改送別的鍵，不送 Ctrl+C，因為那會被當成中斷訊號。
- 沒選到東西時會還原原本的剪貼簿內容，不會被清掉。

## 注意事項

- 不支援 Ctrl+C 的程式（部分遊戲、Java 自繪介面、遠端桌面內部）不會有效果。
- 要在「以系統管理員身分執行」的視窗裡生效，這個程式也要用管理員權限執行。
- 預設排除檔案總管與桌面，避免變成「複製檔案」。

## 版本

- v4：快速鍵可以自訂（設定視窗、`settings.ini`）；安裝和移除不再關掉其他 AutoHotkey 程式。
- v3：PCMan 改用 Ctrl+Insert；Ctrl+Alt+I 顯示視窗資訊。
- v2：先偵測程式是不是自己已經複製好。
