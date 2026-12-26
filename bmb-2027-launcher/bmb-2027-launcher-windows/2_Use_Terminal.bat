@echo off
REM 2_Use_Terminal.bat - Double-click launcher for the BMB Lin4Neuro tutorial environment.
REM Opens a bash shell in the running container (started by 2_Start_Lin4Neuro_*).
REM Runs lib\open_terminal.ps1; -ExecutionPolicy Bypass applies to this process only and
REM does not change any system setting.
REM
REM If Windows Terminal is installed and this is not already running in it
REM (WT_SESSION is unset), the script is started again in a new Windows
REM Terminal window: copy and paste, colours and resizing work better there
REM than in the old console. Windows 11 often opens .bat files in Windows
REM Terminal already, in which case WT_SESSION is set and nothing is relaunched.
REM
REM Encoding: this file must be Shift-JIS (CP932) with CRLF, so that the
REM Japanese text below is readable in the console (chcp 932 is the default
REM on a Japanese Windows). The .ps1 files are UTF-8 with BOM instead.

title BMB Lin4Neuro - ターミナル

if not defined WT_SESSION (
    where wt.exe >nul 2>&1
    if not errorlevel 1 (
        start "" wt.exe --title "BMB Lin4Neuro - Terminal" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0lib\open_terminal.ps1"
        if not errorlevel 1 exit /b 0
    )
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0lib\open_terminal.ps1"

REM The PowerShell script pauses on its own when something went wrong. This
REM pause is only reached when PowerShell itself could not be started
REM (errorlevel 9009 = command not found).
if errorlevel 9009 (
    echo.
    echo PowerShell を起動できませんでした。
    echo 筑波大学の根本清貴先生 ^(kiyotaka_at_nemotos.net^) にご連絡ください。
    pause
)
