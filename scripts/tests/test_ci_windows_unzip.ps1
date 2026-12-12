$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$helper = Join-Path $repoRoot 'scripts/ensure_ci_windows_unzip.ps1'
$fixtureRoot = Join-Path $repoRoot ('build/ci-unzip-regression-' + [Guid]::NewGuid().ToString('N') + ' with spaces')
New-Item -ItemType Directory -Path $fixtureRoot | Out-Null
$gitBash = Join-Path $env:ProgramFiles 'Git/bin/bash.exe'
if (!(Test-Path -LiteralPath $gitBash)) {
  throw 'This integration test requires existing Git Bash; it never installs software.'
}

$sourceDirectory = Join-Path $fixtureRoot 'source'
$destination = Join-Path $fixtureRoot 'extracted archive'
$relative = 'flutter/bin/cache/dart-sdk/version'
New-Item -ItemType Directory -Path (Split-Path (Join-Path $sourceDirectory $relative)), (Split-Path (Join-Path $destination $relative)) | Out-Null
[IO.File]::WriteAllText((Join-Path $sourceDirectory $relative), 'SDK fixture content')
[IO.File]::WriteAllText((Join-Path $destination $relative), 'stale destination')
$archive = Join-Path $fixtureRoot 'SDK archive with spaces.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($sourceDirectory, $archive)
$missingPath = Join-Path $fixtureRoot 'empty path'
New-Item -ItemType Directory -Path $missingPath | Out-Null
$missingPosixPath = & $gitBash --noprofile --norc -c 'cygpath -u "$1"' -- $missingPath
if ($LASTEXITCODE -ne 0 -or !$missingPosixPath) { throw 'Git Bash could not start the isolated extraction regression.' }
$missingPosixPath = $missingPosixPath.Trim()

# setup.sh:54 at the failing flutter-action commit uses exactly this command.
# An empty command PATH reproduces its exit127; adding only our wrapper repairs
# the same invocation, including nested extraction and -o overwrite semantics.
$extraction = 'PATH="$3"; archive_local="$1"; unzip -q -o "$archive_local" -d "$2"'
$baselineOutput = & $gitBash --noprofile --norc -e -o pipefail -c $extraction -- $archive $destination $missingPosixPath 2>&1
$baselineExit = $LASTEXITCODE
if ($baselineExit -ne 127 -or "$baselineOutput" -notmatch 'unzip: command not found') {
  throw "Expected the original missing-unzip failure, got exit $baselineExit"
}

$savedEnvironment = @{}
foreach ($key in @('GITHUB_ACTIONS', 'RUNNER_OS', 'GITHUB_PATH', 'RUNNER_TEMP', 'PATH')) {
  $savedEnvironment[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
}
try {
  $env:GITHUB_ACTIONS = 'false'
  $env:RUNNER_OS = 'Windows'
  $env:GITHUB_PATH = Join-Path $fixtureRoot 'job-path.txt'
  $env:RUNNER_TEMP = $fixtureRoot
  $testedBackends = @()
  foreach ($useTar in @($false, $true)) {
    $env:GITHUB_PATH = Join-Path $fixtureRoot "job-path-$useTar.txt"
    $toolDirectory = Join-Path $fixtureRoot "job tools with apostrophe's $useTar"
    $result = (& $helper -ToolDirectory $toolDirectory -UseWindowsTar:$useTar) | ConvertFrom-Json
    if (!$result.verifiedExactFlutterUnzipInvocation -or $result.softwareDownloadedOrInstalled) {
      throw 'The local preflight must use existing executables without installation.'
    }
    $recorded = [IO.File]::ReadAllLines($env:GITHUB_PATH)
    if ($recorded.Count -ne 1 -or $recorded[0] -ne $toolDirectory) { throw 'Only the narrow job-local wrapper directory may be exported.' }
    if ((Get-ChildItem -LiteralPath $toolDirectory -File | Where-Object Name -eq 'unzip').Count -ne 1) { throw 'The unzip command wrapper is missing.' }
    $repairedPosixPath = (& $gitBash --noprofile --norc -c 'cygpath -u "$1"' -- $toolDirectory).Trim()
    [IO.File]::WriteAllText((Join-Path $destination $relative), 'stale destination')
    & $gitBash --noprofile --norc -e -o pipefail -c $extraction -- $archive $destination $repairedPosixPath
    if ($LASTEXITCODE -ne 0) { throw "The actual Flutter unzip call still fails: exit $LASTEXITCODE" }
    if ([IO.File]::ReadAllText((Join-Path $destination $relative)) -ne 'SDK fixture content') {
      throw 'The repaired unzip call did not preserve the nested SDK path and overwrite its old content.'
    }
    $testedBackends += $result.backend
  }
  if ([Environment]::GetEnvironmentVariable('PATH', 'Process') -ne $savedEnvironment['PATH']) {
    throw 'The preflight changed the caller process PATH instead of only exporting the job path.'
  }
} finally {
  foreach ($key in $savedEnvironment.Keys) {
    [Environment]::SetEnvironmentVariable($key, $savedEnvironment[$key], 'Process')
  }
}

$coveredJobs = @()
foreach ($workflow in @('build_distribution.yml', 'test_windows_distribution.yml', 'diary_tests.yml')) {
  $text = [IO.File]::ReadAllText((Join-Path $repoRoot ".github/workflows/$workflow"))
  foreach ($job in [regex]::Matches($text, '(?ms)^  (?<id>[a-zA-Z0-9_-]+):\r?\n(?<body>.*?)(?=^  [a-zA-Z0-9_-]+:\r?$|\z)')) {
    $body = $job.Groups['body'].Value
    if ($body -notmatch 'runs-on:\s*windows' -or $body -notmatch 'uses:\s*subosito/flutter-action@v2') { continue }
    $bootstrap = $body.IndexOf('./scripts/ensure_ci_windows_unzip.ps1')
    $flutter = $body.IndexOf('uses: subosito/flutter-action@v2')
    if ($bootstrap -lt 0 -or $bootstrap -ge $flutter) { throw "$workflow/$($job.Groups['id'].Value) installs Flutter before the unzip preflight." }
    $coveredJobs += "$workflow/$($job.Groups['id'].Value)"
  }
}
if ($coveredJobs.Count -eq 0) { throw 'No Windows Flutter jobs were checked.' }
@{
  passed = $true
  originalMissingUnzipExit = $baselineExit
  sameInvocationExtractsAndOverwrites = $true
  archiveAndDestinationPathsWithSpaces = $true
  jobWrapperPathWithApostrophe = $true
  testedBackends = @($testedBackends | Select-Object -Unique)
  coveredWindowsFlutterJobDefinitions = $coveredJobs
  softwareInstalled = $false
  machinePathOrSdkModified = $false
  fixtures = $fixtureRoot
} | ConvertTo-Json -Compress | Write-Output
$global:LASTEXITCODE = 0
exit 0
