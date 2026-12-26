@echo off
REM 0_Check_Environment.bat - Double-click launcher for the BMB Lin4Neuro tutorial environment.
REM Runs lib\check_environment.ps1; -ExecutionPolicy Bypass applies to this process only and
REM does not change any system setting.
REM
REM Encoding: this file must be Shift-JIS (CP932) with CRLF, so that the
REM Japanese text below is readable in the console (chcp 932 is the default
REM on a Japanese Windows). The .ps1 files are UTF-8 with BOM instead.

title BMB Lin4Neuro - 動作環境チェック

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0lib\check_environment.ps1"

REM The PowerShell script pauses on its own. This pause is only reached when
REM PowerShell itself could not be started (errorlevel 9009 = command not found).
if errorlevel 9009 (
    echo.
    echo PowerShell を起動できませんでした。
    echo 筑波大学の根本清貴先生 ^(kiyotaka_at_nemotos.net^) にご連絡ください。
    pause
)
