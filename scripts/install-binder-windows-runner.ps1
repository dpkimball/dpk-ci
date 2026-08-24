# Register a GitHub Actions runner on this Windows machine for binder CI.
# Label: product-ci-windows (binder-ci-matrix.yml + binder-desktop-release.yml).
#
# Prerequisites:
#   - 64-bit Windows with Git and Visual Studio Build Tools (MSVC) for x86_64-pc-windows-msvc
#   - rustup (https://rustup.rs) recommended
#   - Run this script in an elevated PowerShell
#
# Token (from a machine with gh, expires ~1h):
#   gh auth switch -u dpkimball
#   gh api -X POST repos/dpkimball/binder-desktop/actions/runners/registration-token --jq .token
#
# Then:
#   $env:RUNNER_TOKEN = '<token>'
#   powershell -ExecutionPolicy Bypass -File install-binder-windows-runner.ps1

$ErrorActionPreference = "Stop"
$Version = "2.336.0"
$InstallDir = Join-Path $env:USERPROFILE "CICD\binder-desktop"
$Token = $env:RUNNER_TOKEN
if (-not $Token) {
    Write-Error "Set RUNNER_TOKEN to a binder registration token (see script header)."
}

New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
Set-Location $InstallDir

$Zip = "actions-runner-win-x64-$Version.zip"
$Url = "https://github.com/actions/runner/releases/download/v$Version/$Zip"
if (-not (Test-Path "config.cmd")) {
    Write-Host "Downloading $Url"
    Invoke-WebRequest -Uri $Url -OutFile $Zip
    Expand-Archive -Path $Zip -DestinationPath . -Force
    Remove-Item $Zip
}

if (-not (Test-Path ".runner")) {
    & .\config.cmd --unattended `
        --url "https://github.com/dpkimball/binder-desktop" `
        --token $Token `
        --name $env:COMPUTERNAME `
        --labels product-ci-windows `
        --work _work `
        --replace
}

& .\svc.cmd install
& .\svc.cmd start
Write-Host "Runner installed. Confirm: gh api repos/dpkimball/binder-desktop/actions/runners"
