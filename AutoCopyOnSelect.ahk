#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent
; ==========================================================
;  AutoCopyOnSelect  v4
;  滑鼠左鍵拖曳選取後自動複製，並跳出「已複製」提示
;
;  預設快速鍵（可自訂：系統匣圖示按右鍵 →「設定快速鍵…」）
;    Ctrl+Alt+S 暫停/恢復   Ctrl+Alt+Q 結束
;    Ctrl+Alt+I 顯示目前視窗資訊（設定用）
;  自訂的快速鍵存在同資料夾的 settings.ini
; ==========================================================

; ---------------------- 可調參數 ----------------------
DRAG_THRESHOLD := 5
COPY_DELAY := 60            ; 放開滑鼠後等幾毫秒（給程式時間完成自己的複製）
ENABLE_DOUBLE_CLICK := true
TOAST_MS := 1000
SHOW_PREVIEW := true
TOAST_BG := "202020"
TOAST_FG := "FFFFFF"

; 不觸發的視窗（Ctrl+C 在這裡是複製檔案）
EXCLUDE_CLASSES := ["CabinetWClass", "ExploreWClass", "Progman", "WorkerW"]

; 特定程式的複製方式。左邊是 exe 或視窗類別的「部分字串」(小寫)
;   ""           = 該程式選取時就自己複製了，不要送任何按鍵
;   "^{Insert}"  = 送 Ctrl+Insert
;   "^+c"        = 送 Ctrl+Shift+C
; 絕對不要對 telnet / 終端機類程式送 ^c，那會被當成中斷訊號送給主機
APP_COPY_KEYS := Map(
    "pcman",   "^{Insert}",  ; PCMan（含 Combo / BBI）：複製鍵是 Ctrl+Insert（已實測）
    "putty",   "",           ; PuTTY 同樣選取即複製
    "kitty",   "",
    "mintty",  "^+{Insert}",
    "windowsterminal", "^+c",
    "conhost", "^{Insert}"
)

; 一般程式的嘗試順序：先 Ctrl+C，失敗再試 Ctrl+Insert
FALLBACK_KEYS := ["^c", "^{Insert}"]
; ------------------------------------------------------

; ---------------------- 快速鍵 ----------------------
; 預設值。使用者自訂的值存在 settings.ini 的 [Hotkeys]，寫法是 AutoHotkey 的
; 按鍵記號：^ = Ctrl、! = Alt、+ = Shift、# = Win。留空 = 不使用快速鍵。
SETTINGS_FILE := A_ScriptDir "\settings.ini"
HK_ITEMS := [
    ["toggle", "暫停 / 恢復",  "^!s"],
    ["info",   "視窗資訊",     "^!i"],
    ["quit",   "結束",         "^!q"]
]
HK_ACTIONS := Map(
    "toggle", (*) => ToggleEnabled(),
    "info",   (*) => ShowWindowInfo(),
    "quit",   (*) => ExitApp()
)
hk := Map()                 ; 目前設定：名稱 -> 按鍵
hkActive := Map()           ; 目前已註冊成功的：名稱 -> 按鍵
settingsGui := ""
; ------------------------------------------------------

enabled := true
toastGui := ""

TraySetIcon("shell32.dll", 135)
LoadHotkeys()
startupFailed := ApplyHotkeys()
BuildTray()
UpdateTray()
if (startupFailed.Length > 0)
    ShowToast("這些快速鍵無法使用：" Join(startupFailed, "、") "`n請到系統匣右鍵 →「設定快速鍵…」修改")
for arg in A_Args {
    if (arg = "/settings")                ; 啟動時直接開設定視窗
        OpenSettings()
}


~LButton:: {
    global enabled, DRAG_THRESHOLD, ENABLE_DOUBLE_CLICK
    static lastClick := 0, lastX := 0, lastY := 0

    if !enabled
        return
    if IsExcluded()
        return

    beforeSig := ClipSignature()          ; 記下選取「之前」的剪貼簿狀態
    MouseGetPos(&x1, &y1)
    t1 := A_TickCount
    KeyWait("LButton")
    MouseGetPos(&x2, &y2)

    dragged := (Abs(x2 - x1) > DRAG_THRESHOLD) || (Abs(y2 - y1) > DRAG_THRESHOLD)

    isDouble := false
    if (!dragged && (A_TickCount - t1) < 250) {
        if (A_TickCount - lastClick < 400 && Abs(x2 - lastX) < 5 && Abs(y2 - lastY) < 5)
            isDouble := true
        lastClick := A_TickCount, lastX := x2, lastY := y2
    }

    if (dragged || (ENABLE_DOUBLE_CLICK && isDouble))
        DoCopy(beforeSig)
}


DoCopy(beforeSig) {
    global COPY_DELAY

    Sleep(COPY_DELAY)

    ; --- 第一關：程式是不是自己就複製好了？（PCMan / PuTTY 這類） ---
    if (ClipSignature() != beforeSig) {
        txt := ""
        try txt := A_Clipboard
        if (txt != "") {
            ShowToast(BuildMessage(txt))
            return                        ; 已經好了，什麼都別做
        }
    }

    ; --- 第二關：依程式決定要送哪些按鍵 ---
    keys := GetCopyKeys()
    if (keys.Length = 0)
        return                            ; 這程式不該送按鍵，安靜結束

    saved := ClipboardAll()
    for k in keys {
        A_Clipboard := ""
        SendCleanly(k)
        if ClipWait(0.35, 0) {
            txt := ""
            try txt := A_Clipboard
            ShowToast(BuildMessage(txt))
            return
        }
    }
    A_Clipboard := saved                  ; 都失敗，原封不動還原
}


; 查表決定複製按鍵；找不到就用一般的嘗試順序
GetCopyKeys() {
    global APP_COPY_KEYS, FALLBACK_KEYS
    proc := "", cls := ""
    try proc := StrLower(WinGetProcessName("A"))
    try cls := StrLower(WinGetClass("A"))

    for name, keys in APP_COPY_KEYS {
        if (InStr(proc, name) || InStr(cls, name))
            return (keys = "") ? [] : [keys]
    }
    return FALLBACK_KEYS
}


; 送按鍵前先暫時放開實體按著的 Shift/Alt/Win，避免變成別的組合鍵
SendCleanly(keys) {
    mods := "", restore := ""
    for key in ["Shift", "Alt", "LWin", "RWin"] {
        if GetKeyState(key, "P") {
            mods .= "{" key " up}"
            restore .= "{" key " down}"
        }
    }
    Send(mods keys restore)
}


; 剪貼簿的廉價指紋，用來判斷內容有沒有變
ClipSignature() {
    t := ""
    try t := A_Clipboard
    if (t = "")
        return "<empty>"
    return StrLen(t) "|" SubStr(t, 1, 80)
}


BuildMessage(txt) {
    global SHOW_PREVIEW
    if (txt = "")
        return "✓ 已複製"

    msg := "✓ 已複製 " StrLen(txt) " 字"
    if (SHOW_PREVIEW) {
        p := Trim(RegExReplace(txt, "\s+", " "))
        if (StrLen(p) > 26)
            p := SubStr(p, 1, 26) "…"
        if (p != "")
            msg .= "`n" p
    }
    return msg
}


ShowToast(text) {
    global toastGui, TOAST_MS, TOAST_BG, TOAST_FG
    CloseToast()

    g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08000000")
    g.BackColor := TOAST_BG
    g.SetFont("s10 c" TOAST_FG, "Microsoft JhengHei UI")
    g.MarginX := 14
    g.MarginY := 10
    g.Add("Text", , text)

    MouseGetPos(&mx, &my)
    g.Show("Hide NoActivate")
    WinGetPos(, , &w, &h, g.Hwnd)

    x := mx + 18, y := my + 22
    if (x + w > A_ScreenWidth)
        x := A_ScreenWidth - w - 6
    if (y + h > A_ScreenHeight)
        y := my - h - 12
    if (x < 0)
        x := 6
    if (y < 0)
        y := 6

    g.Show("x" x " y" y " NoActivate")
    try WinSetTransparent(232, g.Hwnd)

    toastGui := g
    SetTimer(CloseToast, -TOAST_MS)
}


CloseToast() {
    global toastGui
    if IsObject(toastGui) {
        try toastGui.Destroy()
        toastGui := ""
    }
}


IsExcluded() {
    global EXCLUDE_CLASSES
    cls := ""
    try cls := WinGetClass("A")
    catch
        return false
    for c in EXCLUDE_CLASSES {
        if (cls = c)
            return true
    }
    return false
}


; 診斷用：告訴我目前視窗的 exe 與類別名稱，方便加規則
ShowWindowInfo() {
    cls := "?", proc := "?", title := "?"
    try {
        cls := WinGetClass("A")
        proc := WinGetProcessName("A")
        title := WinGetTitle("A")
    }
    keys := GetCopyKeys()
    rule := (keys.Length = 0) ? "不送按鍵（程式自己複製）" : "送出 " Join(keys, " → ")

    info := "處理程序 (exe)：`t" proc
        . "`n視窗類別 (class)：`t" cls
        . "`n視窗標題：`t" title
        . "`n`n目前套用規則：`t" rule
    A_Clipboard := info
    MsgBox(info "`n`n（以上內容已複製到剪貼簿）", "AutoCopyOnSelect 視窗資訊", "Iconi")
}


Join(arr, sep) {
    s := ""
    for v in arr
        s .= (s = "" ? "" : sep) v
    return s
}


ToggleEnabled() {
    global enabled
    enabled := !enabled
    UpdateTray()
    ShowToast(enabled ? "自動複製：開啟" : "自動複製：暫停")
}


UpdateTray() {
    global enabled
    A_IconTip := "AutoCopyOnSelect – " (enabled ? "啟用中" : "已暫停")
}


; ====================== 快速鍵設定 ======================

; 從 settings.ini 讀快速鍵；沒有檔案或沒有那一項就用預設值
LoadHotkeys() {
    global hk, HK_ITEMS, SETTINGS_FILE
    for item in HK_ITEMS
        hk[item[1]] := Trim(IniRead(SETTINGS_FILE, "Hotkeys", item[1], item[3]))
}


SaveHotkeys() {
    global hk, HK_ITEMS, SETTINGS_FILE
    for item in HK_ITEMS
        IniWrite(hk[item[1]], SETTINGS_FILE, "Hotkeys", item[1])
}


; 先取消舊的，再照 hk 註冊。回傳註冊失敗的項目說明（陣列）
ApplyHotkeys() {
    global hk, hkActive, HK_ITEMS, HK_ACTIONS
    SuspendHotkeys()
    failed := []
    for item in HK_ITEMS {
        name := item[1], key := hk[name]
        if (key = "")
            continue
        try {
            Hotkey(key, HK_ACTIONS[name], "On")
            hkActive[name] := key
        } catch {
            failed.Push(item[2] "（" key "）")
        }
    }
    return failed
}


; 暫時取消所有快速鍵（開設定視窗時用，才不會一按就觸發）
SuspendHotkeys() {
    global hkActive
    for name, key in hkActive {
        try Hotkey(key, "Off")
    }
    hkActive := Map()
}


; "^!s" -> "Ctrl+Alt+S"
HumanKey(key) {
    if (key = "")
        return ""
    mods := ""
    while (StrLen(key) > 1 && InStr("^!+#", SubStr(key, 1, 1))) {
        mods .= SubStr(key, 1, 1)
        key := SubStr(key, 2)
    }
    out := ""
    for pair in [["^", "Ctrl"], ["!", "Alt"], ["+", "Shift"], ["#", "Win"]] {   ; 固定順序
        if InStr(mods, pair[1])
            out .= pair[2] "+"
    }
    return out (StrLen(key) = 1 ? StrUpper(key) : key)
}


; 系統匣選單（快速鍵改了就重建，讓選單上顯示的按鍵跟著變）
BuildTray() {
    global hk, HK_ITEMS, HK_ACTIONS
    A_TrayMenu.Delete()
    first := ""
    for item in HK_ITEMS {
        label := item[2] (hk[item[1]] = "" ? "" : "`t" HumanKey(hk[item[1]]))
        if (item[1] = "quit") {
            A_TrayMenu.Add("設定快速鍵…", (*) => OpenSettings())
            A_TrayMenu.Add()
        }
        A_TrayMenu.Add(label, HK_ACTIONS[item[1]])
        if (first = "")
            first := label
    }
    A_TrayMenu.Default := first
}


OpenSettings() {
    global settingsGui, hk, HK_ITEMS
    if IsObject(settingsGui) {
        settingsGui.Show()
        return
    }
    SuspendHotkeys()

    g := Gui("+AlwaysOnTop", "AutoCopyOnSelect 快速鍵設定")
    g.SetFont("s10", "Microsoft JhengHei UI")
    g.MarginX := 16
    g.MarginY := 14
    g.Add("Text", "xm w360", "點一下欄位，再按下想用的組合鍵（要包含 Ctrl、Alt 或 Shift）。`n按 Backspace 清空 = 這一項不用快速鍵。")

    ctrls := Map()
    for item in HK_ITEMS {
        g.Add("Text", "xm y+14 w110", item[2])
        ; Hotkey 控制項不支援 Win 鍵；含 Win 的設定在這裡顯示成空白，存檔時保留原值
        shown := InStr(hk[item[1]], "#") ? "" : hk[item[1]]
        ctrls[item[1]] := g.Add("Hotkey", "x+10 yp-3 w240", shown)
    }
    g.Add("Text", "xm y+14 w360 c666666", "要用 Win 鍵的組合，請直接編輯 settings.ini。")

    g.Add("Button", "xm y+14 w100 Default", "儲存").OnEvent("Click", (*) => SaveSettings(ctrls))
    g.Add("Button", "x+10 w120", "恢復預設值").OnEvent("Click", (*) => ResetSettings(ctrls))
    g.Add("Button", "x+10 w100", "取消").OnEvent("Click", (*) => CloseSettings())
    g.OnEvent("Close", (*) => CloseSettings())
    g.OnEvent("Escape", (*) => CloseSettings())

    settingsGui := g
    g.Show()
}


ResetSettings(ctrls) {
    global HK_ITEMS
    for item in HK_ITEMS
        ctrls[item[1]].Value := item[3]
}


SaveSettings(ctrls) {
    global hk, HK_ITEMS, settingsGui, SETTINGS_FILE
    picked := Map(), seen := Map()
    for item in HK_ITEMS {
        name := item[1], v := ctrls[name].Value
        if (v = "" && InStr(hk[name], "#"))
            v := hk[name]                 ; Win 鍵組合：控制項顯示不出來，保留原值
        if (v != "") {
            if (!RegExMatch(v, "^[\^!+#]") && !RegExMatch(v, "i)^F\d+$")) {
                MsgBox("「" item[2] "」的快速鍵要包含 Ctrl、Alt 或 Shift（或用 F1–F12），`n不然平常打字就會觸發。", "AutoCopyOnSelect", "Icon! Owner" settingsGui.Hwnd)
                return
            }
            if seen.Has(StrLower(v)) {
                MsgBox("「" seen[StrLower(v)] "」和「" item[2] "」用了同一組快速鍵，請改其中一個。", "AutoCopyOnSelect", "Icon! Owner" settingsGui.Hwnd)
                return
            }
            seen[StrLower(v)] := item[2]
        }
        picked[name] := v
    }

    hk := picked
    saved := true
    try SaveHotkeys()
    catch
        saved := false
    settingsGui.Destroy()
    settingsGui := ""
    failed := ApplyHotkeys()
    BuildTray()
    if (!saved)
        MsgBox("設定檔寫不進去：" SETTINGS_FILE "`n這次的設定只到程式關閉前有效。", "AutoCopyOnSelect", "Icon!")
    if (failed.Length > 0)
        MsgBox("這些快速鍵註冊失敗，可能被別的程式占用：`n" Join(failed, "`n"), "AutoCopyOnSelect", "Icon!")
    else
        ShowToast("快速鍵已更新")
}


CloseSettings() {
    global settingsGui
    if IsObject(settingsGui) {
        settingsGui.Destroy()
        settingsGui := ""
    }
    ApplyHotkeys()                        ; 沒改，恢復原本的快速鍵
}
