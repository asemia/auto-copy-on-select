@echo off
chcp 65001 >nul 2>&1
setlocal EnableDelayedExpansion
title AutoCopyOnSelect 安裝程式

set "TARGET=%LOCALAPPDATA%\AutoCopyOnSelect"
set "SRC=%~dp0"
set "STARTUP=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup"

echo.
echo  ==========================================
echo    AutoCopyOnSelect  安裝程式
echo    選取文字後自動複製 + 已複製提示
echo  ==========================================
echo.

if not exist "%SRC%AutoCopyOnSelect.ahk" (
    echo  [錯誤] 找不到 AutoCopyOnSelect.ahk
    echo  請確認這兩個檔案放在同一個資料夾。
    echo.
    pause
    exit /b 1
)

echo  [1/4] 檢查 AutoHotkey v2 ...
call :FindAHK
if defined AHK goto :HaveAHK

echo        未安裝，正在透過 winget 下載安裝（需要網路）...
echo.
winget install --id AutoHotkey.AutoHotkey -e --silent --accept-source-agreements --accept-package-agreements
echo.
call :FindAHK

if not defined AHK (
    echo  [錯誤] AutoHotkey v2 安裝失敗。
    echo  請手動前往 https://www.autohotkey.com/ 下載 v2 安裝後，再執行本程式。
    echo.
    pause
    exit /b 1
)

:HaveAHK
echo        找到：!AHK!
echo.

echo  [2/4] 複製程式檔案 ...
if not exist "%TARGET%" mkdir "%TARGET%" >nul 2>&1
rem 已經裝過：先備份舊版。settings.ini（自訂的快速鍵）不會被動到。
if exist "%TARGET%\AutoCopyOnSelect.ahk" copy /y "%TARGET%\AutoCopyOnSelect.ahk" "%TARGET%\AutoCopyOnSelect.ahk.bak" >nul
copy /y "%SRC%AutoCopyOnSelect.ahk" "%TARGET%\" >nul
if exist "%SRC%uninstall.bat" copy /y "%SRC%uninstall.bat" "%TARGET%\" >nul
echo        已安裝到 %TARGET%
echo.

echo  [3/4] 開機自動啟動
choice /c YN /n /m "        要在每次開機時自動執行嗎？ (Y=是 / N=否) "
if errorlevel 2 (
    echo        略過。
) else (
    powershell -NoProfile -ExecutionPolicy Bypass -Command ^
      "$s=(New-Object -ComObject WScript.Shell).CreateShortcut('%STARTUP%\AutoCopyOnSelect.lnk'); $s.TargetPath='!AHK!'; $s.Arguments='\"%TARGET%\AutoCopyOnSelect.ahk\"'; $s.WorkingDirectory='%TARGET%'; $s.Description='AutoCopyOnSelect'; $s.Save()" >nul 2>&1
    if exist "%STARTUP%\AutoCopyOnSelect.lnk" (
        echo        已加入開機啟動。
    ) else (
        echo        [警告] 開機捷徑建立失敗，可稍後手動處理。
    )
)
echo.

echo  [4/4] 啟動程式 ...
rem 程式設了 #SingleInstance Force，重新啟動會自動取代舊的那一個，不用關掉其他 AutoHotkey 程式。
start "" "!AHK!" "%TARGET%\AutoCopyOnSelect.ahk"
echo.
echo  ------------------------------------------
echo   安裝完成！程式已在系統匣（右下角）執行。
echo.
echo    用滑鼠拖曳選取文字  ^-^>  自動複製
echo    Ctrl + Alt + S      暫停 / 恢復
echo    Ctrl + Alt + Q      結束程式
echo.
echo   快速鍵可以自己改：在系統匣圖示上按右鍵，選「設定快速鍵…」
echo.
echo   要移除，請執行 %TARGET%\uninstall.bat
echo  ------------------------------------------
echo.
pause
exit /b 0


:FindAHK
set "AHK="
for %%P in (
  "%ProgramFiles%\AutoHotkey\v2\AutoHotkey64.exe"
  "%ProgramFiles%\AutoHotkey\v2\AutoHotkey32.exe"
  "%ProgramFiles%\AutoHotkey\v2\AutoHotkey.exe"
  "%ProgramFiles(x86)%\AutoHotkey\v2\AutoHotkey32.exe"
  "%LOCALAPPDATA%\Programs\AutoHotkey\v2\AutoHotkey64.exe"
  "%LOCALAPPDATA%\Programs\AutoHotkey\v2\AutoHotkey32.exe"
) do (
  if exist %%P if not defined AHK set "AHK=%%~P"
)
exit /b 0
