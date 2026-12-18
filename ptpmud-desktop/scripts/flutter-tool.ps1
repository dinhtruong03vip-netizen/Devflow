function Find-DevFlowFlutter {
    param([string]$FlutterPath)
    if ($FlutterPath) {
        if (-not (Test-Path -LiteralPath $FlutterPath -PathType Leaf)) {
            throw "Flutter executable does not exist: $FlutterPath"
        }
        return (Resolve-Path -LiteralPath $FlutterPath).Path
    }
    $command = Get-Command flutter -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    if ($env:FLUTTER_ROOT) {
        $candidate = Join-Path $env:FLUTTER_ROOT 'bin/flutter.bat'
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    $sdkFolder = Join-Path $env:USERPROFILE 'FlutterSDK'
    foreach ($candidate in @(
        (Join-Path $sdkFolder 'flutter/bin/flutter.bat'),
        (Join-Path $sdkFolder '*/flutter/bin/flutter.bat')
    )) {
        $match = Get-Item -Path $candidate -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($match) { return $match.FullName }
    }
    throw 'Flutter was not found. Set FLUTTER_ROOT, add Flutter to PATH, or pass -FlutterPath.'
}

function Invoke-DevFlowFlutter {
    param([string]$Executable, [string[]]$Arguments)
    $previousPreference = $ErrorActionPreference
    try {
        # Preserve Flutter's complete diagnostic when stderr is redirected in Windows PowerShell.
        $ErrorActionPreference = 'Continue'
        & $Executable @Arguments
        $flutterExitCode = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousPreference }
    if ($flutterExitCode -ne 0) {
        throw "Flutter failed (exit $flutterExitCode). Review the diagnostic above; run flutter doctor -v for Windows toolchain requirements."
    }
}
