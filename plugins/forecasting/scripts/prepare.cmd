@echo off
setlocal EnableExtensions DisableDelayedExpansion
if /i not "%CD%"=="%USERPROFILE%\Decision614" (
    echo Open Decision614 directly inside your home folder. 1>&2
    exit /b 1
)
for /f "eol=| delims=" %%F in ('dir /b /a 2^>nul') do if /i not "%%F"=="desktop.ini" (
    echo Keep existing files. Use an empty Decision614 or reopen the prepared Forecasting project. 1>&2
    exit /b 1
)

mkdir Forecasting || exit /b 1
mkdir Forecasting\.codex Forecasting\.course\tmp || exit /b 1
chcp 65001 >nul || exit /b 1
set "scratch=%CD:\=/%/Forecasting/.course/tmp"
rem Line numbers keep blank lines so R can verify the exact profile.
>Forecasting\.codex\config.toml (
    for /f "tokens=1,* delims=:" %%N in ('%SystemRoot%\System32\findstr.exe /n "^" "%~dp0desktop-profile.toml"') do (
        set "line=%%O"
        setlocal EnableDelayedExpansion
        if "!line:~0,9!"=="#windows " set "line=!line:~9!"
        if "!line:~-11,10!"=="COURSE_TMP" set "line=!line:~0,-11!!scratch!""
        if not "!line:~0,5!"=="#mac " echo(!line!
        endlocal
    )
)
%SystemRoot%\System32\findstr.exe /b /c:"default_permissions =" Forecasting\.codex\config.toml >nul || exit /b 1
>outside.txt echo Decision 614 permission check only.
if not exist outside.txt exit /b 1
echo Open Decision614/Forecasting in a new local chat. Check for duke_forecasting before continuing.
