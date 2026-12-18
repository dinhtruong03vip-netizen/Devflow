$ErrorActionPreference = 'Stop'
$desktopRoot = Split-Path -Parent $PSScriptRoot
$backendRoot = Join-Path (Split-Path -Parent $desktopRoot) 'ptpmud-backend'
$application = Join-Path $desktopRoot 'build/windows/x64/runner/Release/devflow_desktop.exe'
if (-not (Test-Path -LiteralPath $application)) {
    throw 'Build DevFlow first with ptpmud-desktop/scripts/build.ps1.'
}
$healthUrl = 'http://localhost:8080/api/v1/system/info'
function Test-DevFlowBackend {
    try {
        $response = Invoke-RestMethod -Uri $healthUrl -TimeoutSec 2
        return $response.application -eq 'DevFlow'
    } catch { return $false }
}
if (-not (Test-DevFlowBackend)) {
    $backendScript = Join-Path $backendRoot 'scripts/start.ps1'
    if (-not (Test-Path -LiteralPath $backendScript)) { throw 'The sibling ptpmud-backend project was not found.' }
    $logDirectory = Join-Path $backendRoot '.local'
    New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
    $backendProcess = Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden `
        -ArgumentList ('-NoProfile -File "' + $backendScript + '" -Port 8080') `
        -WorkingDirectory $backendRoot `
        -RedirectStandardOutput (Join-Path $logDirectory 'desktop-backend.stdout.log') `
        -RedirectStandardError (Join-Path $logDirectory 'desktop-backend.stderr.log') -PassThru
    $deadline = (Get-Date).AddSeconds(35)
    while (-not (Test-DevFlowBackend)) {
        if ($backendProcess.HasExited -or (Get-Date) -gt $deadline) {
            throw 'Backend startup failed. Check PostgreSQL and ptpmud-backend/.local/desktop-backend.*.log.'
        }
        Start-Sleep -Milliseconds 300
    }
}
$existing = Get-Process -Name devflow_desktop -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $application }
if ($existing) {
    Write-Host 'DevFlow is already running. Switch to its window.'
} else {
    Start-Process -FilePath $application -WorkingDirectory (Split-Path -Parent $application)
    Write-Host 'DevFlow opened. Backend: http://localhost:8080'
}
