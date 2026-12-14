@echo off
chcp 65001 >nul 2>&1
title AutoCopyOnSelect 移除

set "TARGET=%LOCALAPPDATA%\AutoCopyOnSelect"
set "STARTUP=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup"

echo.
echo   正在移除 AutoCopyOnSelect ...
echo.

rem 只結束執行 AutoCopyOnSelect.ahk 的那一個，不動其他 AutoHotkey 程式
powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -like 'AutoHotkey*' -and $_.CommandLine -like '*AutoCopyOnSelect.ahk*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }" >nul 2>&1
echo   [1/3] 已結束執行中的程式。

if exist "%STARTUP%\AutoCopyOnSelect.lnk" del /q "%STARTUP%\AutoCopyOnSelect.lnk"
echo   [2/3] 已移除開機啟動捷徑。

start "" /d "%LOCALAPPDATA%" cmd /c "timeout /t 2 /nobreak >nul & rmdir /s /q "%TARGET%""
echo   [3/3] 已排定刪除程式檔案。
echo.
echo   移除完成。（AutoHotkey 本身未被移除，如不需要請至「應用程式」自行解除安裝）
echo.
pause
