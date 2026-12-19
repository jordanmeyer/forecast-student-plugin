param([string]$Activity = 'setup', [string]$Option = '')
$ErrorActionPreference = 'Stop'
if (!(Test-Path '.codex/config.toml') -or (Test-Path '../outside.txt' -ErrorAction SilentlyContinue)) {
    throw 'Open Decision614/Forecasting with the duke_forecasting permissions.'
}
function Find-CourseR {
    $locations = @((Get-Command Rscript -ErrorAction SilentlyContinue).Source)
    foreach ($base in @("$env:ProgramFiles\R", "$env:LOCALAPPDATA\Programs\R", "$env:LOCALAPPDATA\R")) {
        $locations += @(Get-ChildItem "$base\R-4.6*\bin\Rscript.exe" -ErrorAction SilentlyContinue | ForEach-Object FullName)
    }
    foreach ($location in $locations) {
        if ($location) {
            & $location --vanilla -e "quit(status=if (getRversion() >= '4.6.0' && getRversion() < '4.7.0') 0L else 1L)"
            if ($LASTEXITCODE -eq 0) {return $location}
        }
    }
}
$r = Find-CourseR
if (!$r) {
    $installer = Join-Path (Get-Location) 'install/R-4.6.1-win.exe'
    New-Item -ItemType Directory -Force (Split-Path $installer) | Out-Null
    & curl.exe -q --fail --location --retry 2 'https://cran.r-project.org/bin/windows/base/old/4.6.1/R-4.6.1-win.exe' -o $installer
    if ($LASTEXITCODE -ne 0) {throw 'Could not retrieve R from CRAN.'}
    if ((Get-FileHash $installer -Algorithm SHA256).Hash -ne 'c5424c40cd70ef85765a55d2ff96bb602b5f30ed536938ff004f14db5db3c2df') {throw 'R installer differs from the verified course digest.'}
    $sig = Get-AuthenticodeSignature $installer
    if ($sig.Status -ne 'Valid') {throw "R installer signature check: $($sig.Status)"}
    Write-Output "Open the verified installer in File Explorer, finish installing R, then retry setup. $installer"
    exit 0
}
& $r --vanilla (Join-Path $PSScriptRoot 'setup.R') $Activity $Option
exit $LASTEXITCODE
