param(
    [string]$ApiUrl = 'http://localhost:8080/api/v1',
    [string]$FlutterPath
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'flutter-tool.ps1')
$flutter = Find-DevFlowFlutter -FlutterPath $FlutterPath
$sourceRoot = Split-Path -Parent $PSScriptRoot
$buildRoot = $sourceRoot
if ($sourceRoot -match '[^\x00-\x7F]') {
    # MSBuild/Flutter's native asset step loses non-ASCII characters on some Windows systems.
    $buildRoot = Join-Path $env:LOCALAPPDATA ('DFB/' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $buildRoot -Force | Out-Null
    & robocopy $sourceRoot $buildRoot /E /XD build .dart_tool .local .git .idea ephemeral /XF *.log /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw 'Could not stage Flutter sources in the temporary build directory.' }
    Write-Host "Building from ASCII staging directory: $buildRoot"
}
Push-Location $buildRoot
try {
    Invoke-DevFlowFlutter $flutter @('pub', 'get')
    Invoke-DevFlowFlutter $flutter @('build', 'windows', '--release', "--dart-define=DEVFLOW_API_URL=$ApiUrl")
    $compiledRelease = Join-Path $buildRoot 'build/windows/x64/runner/Release'
    if (-not (Test-Path -LiteralPath (Join-Path $compiledRelease 'devflow_desktop.exe'))) {
        throw 'Build returned without the expected Windows executable.'
    }
    $release = Join-Path $sourceRoot 'build/windows/x64/runner/Release'
    if ($buildRoot -ne $sourceRoot) {
        New-Item -ItemType Directory -Path $release -Force | Out-Null
        Get-ChildItem -LiteralPath $compiledRelease | Copy-Item -Destination $release -Recurse -Force
    }
    $destination = Join-Path $sourceRoot '.local'
    New-Item -ItemType Directory -Path $destination -Force | Out-Null
    $archive = Join-Path $destination 'DevFlow-windows.zip'
    Compress-Archive -Path (Join-Path $release '*') -DestinationPath $archive -Force
    Write-Host "Application: $(Join-Path $release 'devflow_desktop.exe')"
    Write-Host "Portable archive: $archive"
} finally { Pop-Location }
