param(
    [string]$ApiUrl = 'http://localhost:8080/api/v1',
    [string]$FlutterPath
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'flutter-tool.ps1')
$flutter = Find-DevFlowFlutter -FlutterPath $FlutterPath
$sourceRoot = Split-Path -Parent $PSScriptRoot
if ($sourceRoot -match '[^\x00-\x7F]') {
    & (Join-Path $PSScriptRoot 'build.ps1') -ApiUrl $ApiUrl -FlutterPath $flutter
    $application = Join-Path $sourceRoot 'build/windows/x64/runner/Release/devflow_desktop.exe'
    Start-Process -FilePath $application -WorkingDirectory (Split-Path -Parent $application)
    return
}
Push-Location $sourceRoot
try {
    Invoke-DevFlowFlutter $flutter @('pub', 'get')
    Invoke-DevFlowFlutter $flutter @('run', '-d', 'windows', "--dart-define=DEVFLOW_API_URL=$ApiUrl")
} finally { Pop-Location }
