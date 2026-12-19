@echo off
setlocal EnableExtensions DisableDelayedExpansion
if /i not "%CD%"=="%USERPROFILE%\Decision614\Forecasting" goto unsafe
if not exist ".codex\config.toml" goto unsafe
if exist "..\outside.txt" goto unsafe
if not defined HTTPS_PROXY goto unsafe

for /d %%R in ("C:\Program Files\R\R-4.6.*" "%USERPROFILE%\AppData\Local\Programs\R\R-4.6.*" "%USERPROFILE%\AppData\Local\R\R-4.6.*") do (
    if exist "%%~fR\bin\Rscript.exe" (
        "%%~fR\bin\Rscript.exe" --vanilla "%~dp0setup.R" %* || exit /b 1
        exit /b 0
    )
)

if not exist install mkdir install || exit /b 1
set "installer=%CD%\install\R-4.6.1-win.exe"
set "digest=c5424c40cd70ef85765a55d2ff96bb602b5f30ed536938ff004f14db5db3c2df"
set "system=%SystemRoot%\System32"
"%system%\curl.exe" -q --fail --location --proto "=https" --retry 2 "https://cloud.r-project.org/bin/windows/base/old/4.6.1/R-4.6.1-win.exe" -o "%installer%" || exit /b 1
"%system%\certutil.exe" -hashfile "%installer%" SHA256 | "%system%\findstr.exe" /i /x "%digest%" >nul || goto untrusted
rem Load the Windows signature cmdlet without inheriting a second copy from the app.
set "PSModulePath=%system%\WindowsPowerShell\v1.0\Modules"
"%system%\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -Command "(Get-AuthenticodeSignature -LiteralPath $env:installer).Status" | "%system%\findstr.exe" /x "Valid" >nul || goto untrusted
echo Open the verified "%installer%" in File Explorer. Finish installing R, then retry setup.
exit /b 0

:untrusted
echo R installer checksum or signature failed. Do not open it. 1>&2
exit /b 1

:unsafe
echo Open Decision614/Forecasting with the duke_forecasting permissions and managed network. 1>&2
exit /b 1
