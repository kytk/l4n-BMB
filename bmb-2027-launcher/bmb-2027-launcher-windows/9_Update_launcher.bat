@echo off
REM 9_Update_launcher.bat - Update the BMB Lin4Neuro launcher itself.
REM Runs lib\update_launcher.ps1; -ExecutionPolicy Bypass applies to this process only
REM and does not change any system setting.
REM
REM Encoding: this file must be Shift-JIS (CP932) with CRLF, like the other .bat files.

title BMB Lin4Neuro - ランチャーの更新

REM The update may replace this file while it runs, and cmd.exe reads a .bat line
REM by line. It reads a ( ) block as a whole, so everything from here on is in one
REM block that ends with exit. Do not add anything after it.
(
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0lib\update_launcher.ps1"
    if errorlevel 9009 (
        echo.
        echo PowerShell を起動できませんでした。
        echo 筑波大学の根本清貴先生 ^(kiyotaka_at_nemotos.net^) にご連絡ください。
        pause
    )
    exit /b
)
