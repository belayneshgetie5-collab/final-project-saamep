<#
Default: .\run_web.ps1
Fallback when port 8080 must remain in use: .\run_web.ps1 -WebPort 8081
#>
[CmdletBinding()]
param(
    [ValidateSet('8080', '8081')]
    [int]$WebPort = 8080
)

$ErrorActionPreference = 'Stop'
$flutter = Get-Command flutter -ErrorAction SilentlyContinue

if (-not $flutter) {
    $flutterBin = 'C:\Users\belay\Downloads\flutter_windows_3.50.1-stable\flutter\bin'
    $flutterExecutable = Join-Path $flutterBin 'flutter.bat'
    if (-not (Test-Path $flutterExecutable)) {
        throw "Flutter was not found in PATH or at $flutterExecutable"
    }

    $env:Path = "$flutterBin;$env:Path"
    $flutter = Get-Command flutter -ErrorAction Stop
}

$listenerPids = @(
    Get-NetTCPConnection -LocalPort $WebPort -State Listen -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty OwningProcess -Unique
)

foreach ($listenerPid in $listenerPids) {
    if ($listenerPid -eq $PID) {
        continue
    }

    $listenerProcess = Get-Process -Id $listenerPid -ErrorAction SilentlyContinue
    if ($listenerProcess) {
        Write-Host "Stopping process $($listenerProcess.ProcessName) (PID $listenerPid) on port $WebPort."
        Stop-Process -Id $listenerPid -Force -ErrorAction Stop
    }
}

for ($attempt = 0; $attempt -lt 20; $attempt++) {
    $remainingListeners = @(
        Get-NetTCPConnection -LocalPort $WebPort -State Listen -ErrorAction SilentlyContinue
    )
    if ($remainingListeners.Count -eq 0) {
        break
    }
    Start-Sleep -Milliseconds 250
}

if ($remainingListeners.Count -gt 0) {
    throw "Port $WebPort is still occupied. Close its listener or retry with .\run_web.ps1 -WebPort 8081."
}

Write-Host "Starting SAAMEP in Chrome on port $WebPort."
Push-Location $PSScriptRoot
try {
    & $flutter.Source run -d chrome "--web-port=$WebPort" "--dart-define=SAAMEP_DEMO_MODE=true"
    exit $LASTEXITCODE
}
finally {
    Pop-Location
}
