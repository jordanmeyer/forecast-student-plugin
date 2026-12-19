# First chat. Open the child project to activate its profile.
$ErrorActionPreference = 'Stop'
if ($PWD.Path -ne (Join-Path $env:USERPROFILE 'Decision614')) {
    throw 'Open Decision614 directly inside your home folder.'
}
if (Get-ChildItem -Force | Where-Object Name -ne 'desktop.ini') {
    throw 'Keep existing files. Use an empty Decision614 or reopen the prepared Forecasting project.'
}
New-Item -ItemType Directory -Path 'Forecasting/.codex' | Out-Null
$tmp = (New-Item -ItemType Directory -Path 'Forecasting/.course/tmp').FullName.Replace('\','/')
$profileLines = Get-Content (Join-Path $PSScriptRoot 'desktop-profile.toml') |
    Where-Object { $_ -notmatch '^#mac ' } |
    ForEach-Object { ($_ -replace '^#windows ', '').Replace('COURSE_TMP', $tmp) }
[IO.File]::WriteAllLines((Join-Path $PWD 'Forecasting/.codex/config.toml'), $profileLines)
Set-Content 'outside.txt' 'Decision 614 permission check only.' -Encoding ascii
Write-Output 'Open Decision614/Forecasting as a new Local project. Check for duke_forecasting before continuing.'
