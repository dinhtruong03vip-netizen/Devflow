param([int]$Port = 8080)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$jarPath = Join-Path $projectRoot 'target/ptpmud-backend-0.0.1-SNAPSHOT.jar'
if (-not (Test-Path $jarPath)) { throw 'Run scripts/build.ps1 first.' }
$localDirectory = Join-Path $projectRoot '.local'
$localFile = Join-Path $localDirectory 'application-local.properties'
New-Item -ItemType Directory -Path $localDirectory -Force | Out-Null
$settings = if (Test-Path $localFile) { [System.IO.File]::ReadAllText($localFile) } else { '' }
if (-not $env:DB_PASSWORD -and $settings -notmatch '(?m)^spring\.datasource\.password=') {
    throw 'Set DB_PASSWORD or configure .local/application-local.properties.'
}
if (-not $env:JWT_SECRET -and $settings -notmatch '(?m)^security\.jwt\.secret=') {
    $keyBytes = New-Object byte[] 32
    $random = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $random.GetBytes($keyBytes) } finally { $random.Dispose() }
    $settings += "`r`nsecurity.jwt.secret=" + [Convert]::ToBase64String($keyBytes) + "`r`n"
    [System.IO.File]::WriteAllText($localFile, $settings, (New-Object System.Text.UTF8Encoding($false)))
}
$java = if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin/java.exe' } else { 'java' }
Push-Location $projectRoot
try {
    $ErrorActionPreference = 'Continue'
    & $java -jar 'target/ptpmud-backend-0.0.1-SNAPSHOT.jar' "--server.port=$Port"
    exit $LASTEXITCODE
} finally { Pop-Location }
