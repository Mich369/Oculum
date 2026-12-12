[CmdletBinding()]
param(
  [string]$UnzipExecutable,
  [string]$BashExecutable,
  [string]$ToolDirectory,
  [switch]$UseWindowsTar
)

$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw 'This Flutter unzip preflight is only for Windows.' }
if (!$env:GITHUB_PATH) { throw 'GITHUB_PATH must identify the job-local path file.' }

function Find-ExistingExecutable([string[]]$Candidates) {
  foreach ($candidate in $Candidates) {
    if ($candidate -and (Test-Path -LiteralPath $candidate -PathType Leaf)) {
      return (Resolve-Path -LiteralPath $candidate).Path
    }
  }
  return $null
}

$gitRoots = [Collections.Generic.List[string]]::new()
$gitCommand = Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if ($gitCommand) {
  $gitParent = Split-Path -Parent $gitCommand.Source
  $gitRoots.Add((Split-Path -Parent $gitParent))
  $gitRoots.Add((Split-Path -Parent (Split-Path -Parent $gitParent)))
}
foreach ($programRoot in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
  if ($programRoot) { $gitRoots.Add((Join-Path $programRoot 'Git')) }
}
if ($BashExecutable) {
  $BashExecutable = Find-ExistingExecutable @($BashExecutable)
} else {
  $BashExecutable = Find-ExistingExecutable @($gitRoots | ForEach-Object { Join-Path $_ 'bin/bash.exe' })
}
if (!$BashExecutable) { throw 'Git Bash is unavailable before the Flutter action.' }

$backend = 'unzip'
if ($UseWindowsTar) {
  $UnzipExecutable = $null
} elseif ($UnzipExecutable) {
  $UnzipExecutable = Find-ExistingExecutable @($UnzipExecutable)
} else {
  $unzipCommand = Get-Command unzip.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  $candidates = @(
    if ($unzipCommand) { $unzipCommand.Source }
    $gitRoots | ForEach-Object { Join-Path $_ 'usr/bin/unzip.exe' }
  )
  $UnzipExecutable = Find-ExistingExecutable $candidates
}
if (!$UnzipExecutable) {
  # Windows ships bsdtar with ZIP extraction support. Use its existing binary;
  # do not install packages, download utilities or change machine configuration.
  $UnzipExecutable = Find-ExistingExecutable @((Join-Path $env:SystemRoot 'System32/tar.exe'))
  if (!$UnzipExecutable) { throw 'Neither unzip nor the Windows-native tar ZIP extractor is available.' }
  $backend = 'windows-tar'
}

if (!$ToolDirectory) {
  if (!$env:RUNNER_TEMP) { throw 'RUNNER_TEMP is required for the job-local unzip directory.' }
  $ToolDirectory = Join-Path $env:RUNNER_TEMP ('oculum-ci-unzip-' + [Guid]::NewGuid().ToString('N'))
}
$ToolDirectory = [IO.Path]::GetFullPath($ToolDirectory)
if (Test-Path -LiteralPath $ToolDirectory) { throw 'The job-local unzip directory must be new.' }
New-Item -ItemType Directory -Path $ToolDirectory | Out-Null

$posixTarget = & $BashExecutable --noprofile --norc -c 'cygpath -u "$1"' -- $UnzipExecutable
if ($LASTEXITCODE -ne 0 -or !$posixTarget) { throw 'Git Bash could not resolve the unzip executable.' }
$quotedTarget = "'" + "$posixTarget".Trim().Replace("'", "'\''") + "'"
# Expose only unzip. Adding all of Git/usr/bin can shadow Windows find/link.
if ($backend -eq 'unzip') {
  $shim = "#!/bin/bash`nexec " + $quotedTarget + ' "$@"' + "`n"
} else {
  # This is deliberately the Flutter action's exact unzip subset, not a
  # replacement for every Info-ZIP command. Native tar overwrites by default.
  $shim = @'
#!/bin/bash
set -eu
if [ "$#" -ne 5 ] || [ "$1" != '-q' ] || [ "$2" != '-o' ] || [ "$4" != '-d' ]; then
  printf '%s\n' 'Windows Flutter unzip adapter supports only -q -o archive -d destination.' >&2
  exit 2
fi
archive_native="$(/usr/bin/cygpath -aw "$3")"
destination_native="$(/usr/bin/cygpath -aw "$5")"
'@
  $shim = $shim.Replace("`r`n", "`n") + "`nexec " + $quotedTarget + ' -xf "$archive_native" -C "$destination_native"' + "`n"
}
[IO.File]::WriteAllText((Join-Path $ToolDirectory 'unzip'), $shim, [Text.UTF8Encoding]::new($false))

# Exercise the exact -q -o archive -d destination call used by
# subosito/flutter-action setup.sh, including spaces, nested files and overwrite.
$probeSource = Join-Path $ToolDirectory 'archive source'
$probeDestination = Join-Path $ToolDirectory 'archive destination'
$probeRelative = 'flutter/bin/probe.txt'
$probeValue = 'Oculum Flutter unzip preflight'
New-Item -ItemType Directory -Path (Join-Path $probeSource 'flutter/bin'), (Join-Path $probeDestination 'flutter/bin') | Out-Null
[IO.File]::WriteAllText((Join-Path $probeSource $probeRelative), $probeValue)
[IO.File]::WriteAllText((Join-Path $probeDestination $probeRelative), 'old content must be overwritten')
$probeArchive = Join-Path $ToolDirectory 'Flutter setup fixture.zip'
[IO.Compression.ZipFile]::CreateFromDirectory($probeSource, $probeArchive)
$previousPath = $env:PATH
try {
  $env:PATH = $ToolDirectory + [IO.Path]::PathSeparator + $previousPath
  & $BashExecutable --noprofile --norc -e -o pipefail -c 'archive_local="$1"; unzip -q -o "$archive_local" -d "$2"' -- $probeArchive $probeDestination
  if ($LASTEXITCODE -ne 0) { throw "Flutter-compatible unzip probe failed: exit $LASTEXITCODE" }
} finally {
  $env:PATH = $previousPath
}
if ([IO.File]::ReadAllText((Join-Path $probeDestination $probeRelative)) -ne $probeValue) {
  throw 'unzip returned success without extracting and overwriting the expected file.'
}
[IO.File]::AppendAllText($env:GITHUB_PATH, $ToolDirectory + "`n", [Text.UTF8Encoding]::new($false))
@{
  unzipExecutable = $UnzipExecutable
  bashExecutable = $BashExecutable
  jobToolDirectory = $ToolDirectory
  backend = $backend
  verifiedExactFlutterUnzipInvocation = $true
  softwareDownloadedOrInstalled = $false
  machinePathOrSdkModified = $false
} | ConvertTo-Json -Compress | Write-Output
