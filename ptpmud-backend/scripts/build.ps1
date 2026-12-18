param([switch]$Postgres, [switch]$SkipTests)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$cacheRoot = Join-Path ([System.IO.Path]::GetTempPath()) 'DevFlow-build-cache'
$buildStage = Join-Path ([System.IO.Path]::GetTempPath()) ('devflow-build-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $cacheRoot, $buildStage -Force | Out-Null
foreach ($entry in @('pom.xml', 'mvnw.cmd', '.mvn', 'src')) {
    Copy-Item -LiteralPath (Join-Path $projectRoot $entry) -Destination (Join-Path $buildStage $entry) -Recurse
}
# Java's Windows launcher can mishandle accented paths. Build in an ASCII temp directory.
$cachedMaven = Join-Path $cacheRoot 'maven'
if (-not (Test-Path (Join-Path $cachedMaven 'bin/mvn.cmd'))) {
    $cachedCommand = Get-ChildItem $cachedMaven -Recurse -Filter mvn.cmd -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cachedCommand) {
        $cachedMaven = $cachedCommand.Directory.Parent.FullName
    } else {
        $existing = Get-ChildItem (Join-Path $projectRoot '.maven-user-home') -Recurse -Filter mvn.cmd -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($existing) {
            New-Item -ItemType Directory -Path $cachedMaven -Force | Out-Null
            Get-ChildItem -LiteralPath $existing.Directory.Parent.FullName -Force | Copy-Item -Destination $cachedMaven -Recurse -Force
        }
    }
}
$repository = Join-Path $cacheRoot 'repository'
$existingRepository = Join-Path $projectRoot '.maven-repository'
if (-not (Test-Path $repository) -and (Test-Path $existingRepository)) {
    Copy-Item -LiteralPath $existingRepository -Destination $repository -Recurse
}
$savedEnvironment = @{}
foreach ($key in @('MAVEN_USER_HOME','SPRING_DATASOURCE_URL','SPRING_DATASOURCE_USERNAME','SPRING_DATASOURCE_PASSWORD')) {
    $savedEnvironment[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
}
try {
    $env:MAVEN_USER_HOME = $cacheRoot
    if ($Postgres) {
        if (-not $env:DB_PASSWORD) { throw 'Set DB_PASSWORD before running build.ps1 -Postgres.' }
        $env:SPRING_DATASOURCE_URL = if ($env:DB_URL) { $env:DB_URL } else { 'jdbc:postgresql://localhost:5432/devflow' }
        $env:SPRING_DATASOURCE_USERNAME = if ($env:DB_USERNAME) { $env:DB_USERNAME } else { 'postgres' }
        $env:SPRING_DATASOURCE_PASSWORD = $env:DB_PASSWORD
    } else {
        # A default build must never accidentally use a caller's live datasource.
        $env:SPRING_DATASOURCE_URL = 'jdbc:h2:mem:devflow_test;DB_CLOSE_DELAY=-1'
        $env:SPRING_DATASOURCE_USERNAME = 'sa'
        $env:SPRING_DATASOURCE_PASSWORD = ''
    }
    $maven = if (Test-Path (Join-Path $cachedMaven 'bin/mvn.cmd')) { Join-Path $cachedMaven 'bin/mvn.cmd' } else { Join-Path $buildStage 'mvnw.cmd' }
    $mavenArgs = @('-B', '-ntp', "-Dmaven.repo.local=$repository", 'package')
    if ($SkipTests) { $mavenArgs += '-DskipTests' }
    Push-Location $buildStage
    try {
        $ErrorActionPreference = 'Continue'
        & $maven @mavenArgs
        $buildExitCode = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        if ($buildExitCode -ne 0) { throw "Build failed. Sources and reports are available in $buildStage" }
    } finally { Pop-Location }
    $target = Join-Path $projectRoot 'target'
    New-Item -ItemType Directory -Path $target -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $buildStage 'target/ptpmud-backend-0.0.1-SNAPSHOT.jar') -Destination $target -Force
    if (Test-Path (Join-Path $buildStage 'target/surefire-reports')) {
        New-Item -ItemType Directory -Path (Join-Path $target 'surefire-reports') -Force | Out-Null
        Copy-Item -Path (Join-Path $buildStage 'target/surefire-reports/*') -Destination (Join-Path $target 'surefire-reports') -Force
    }
    Write-Host "Build complete: $target\ptpmud-backend-0.0.1-SNAPSHOT.jar"
} finally {
    foreach ($key in $savedEnvironment.Keys) { [Environment]::SetEnvironmentVariable($key, $savedEnvironment[$key], 'Process') }
}
