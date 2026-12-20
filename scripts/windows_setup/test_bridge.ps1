# Offline regression of the original four-script bootstrap. Every URL in these
# synthetic records is metadata. All requests are disabled, even on failure.
$ErrorActionPreference = 'Stop'
$root = (Get-Item -LiteralPath "$PSScriptRoot/../..").FullName
$suite = (New-Item -ItemType Directory -Path (Join-Path $root "build/bridge-tests/$([guid]::NewGuid().ToString('N'))")).FullName
. "$root/assets/update/Oculum-Aggiornamento-Incrementale.ps1"
. "$root/assets/update/oculum_incremental_windows.ps1"
function Open-OculumBootstrapResponse { throw 'No network access permitted in tests.' }
function Read-OculumBootstrapApi { throw 'No GitHub access permitted in tests.' }
function Get-OculumBootstrapLatest { return $script:fixtureRelease }
function Get-OculumBootstrapCache { return $script:fixtureCache }
function Read-Host([string]$Prompt) {
  if ($script:answers.Count -eq 0) { throw 'Unexpected consent request' }
  return $script:answers.Dequeue()
}
function Save-OculumBootstrapManifest($asset, [string]$destination) {
  [IO.File]::Copy($script:fixtureIndex,$destination,$true)
  $objects = Join-Path ([IO.Path]::GetDirectoryName($destination)) 'objects'
  [void][IO.Directory]::CreateDirectory($objects)
  foreach ($new in $script:cacheSeed) {
    $file = Join-Path $objects "$($new.sha256).bin"
    if (![IO.File]::Exists($file)) { [IO.File]::WriteAllText($file,$script:runtime[$new.path]) }
  }
}

foreach ($name in @('aux .png','LPT2 .txt','Oculum-20260101120012000.json')) {
  $rejected = $false
  try { Assert-OculumIncrementalRuntimePath "data/flutter_assets/$name" 'oculum.exe' } catch { $rejected = $true }
  if (!$rejected) { throw "Invalid Windows path accepted: $name" }
}
Assert-OculumIncrementalRuntimePath 'data/flutter_assets/assets/Auxilium 2.webp' 'oculum.exe'
Assert-OculumIncrementalRuntimePath 'Oculum-Test.exe' 'Oculum-Test.exe'

$fixtureCache = Join-Path $suite 'cache'
$fixtureIndex = Join-Path $suite 'trusted.json'
$old = Join-Path $suite 'versione precedente'
$exe = Join-Path $old 'oculum.exe'
$run = 12345678901L
$commit = 'a' * 40
$releasePackage = [ordered]@{
  url = "https://github.com/Mich369/Oculum/releases/download/oculum-build-$run/Oculum-Windows-Folder.zip"
  sha256 = 'f' * 64
  bytes = 4096
}
$runtime = [ordered]@{
  'oculum.exe' = 'synthetic program'
  'flutter_windows.dll' = 'synthetic dll'
  'WebView2Loader.dll' = 'synthetic loader'
  'vcruntime140.dll' = 'synthetic crt'
  'vcruntime140_1.dll' = 'synthetic crt2'
  'msvcp140.dll' = 'synthetic cpp'
  'data/app.so' = 'synthetic new app'
  'data/icudtl.dat' = 'synthetic locale'
  'data/flutter_assets/AssetManifest.bin' = 'synthetic inventory'
  'data/flutter_assets/assets/new.webp' = 'synthetic picture'
}
$offset = 10L
$files = @(foreach ($path in $runtime.Keys) {
  $content = $runtime[$path]
  $bytes = [Text.Encoding]::UTF8.GetBytes($content)
  $digest = [Security.Cryptography.SHA256]::Create()
  try { $hash = [BitConverter]::ToString($digest.ComputeHash($bytes)).Replace('-','').ToLowerInvariant() }
  finally { $digest.Dispose() }
  [pscustomobject]@{path=$path; bytes=$bytes.Length; sha256=$hash; method=0; offset=$offset; compressedBytes=$bytes.Length}
  $offset += $bytes.Length + 20
  if ($path -eq 'data/flutter_assets/assets/new.webp') { continue }
  $local = Join-Path $old $path
  [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($local))
  if ($path -eq 'data/app.so') { $content = 'synthetic older app' }
  [IO.File]::WriteAllText($local, $content)
})
$cacheSeed = @($files | Where-Object { $_.path -eq 'data/app.so' -or $_.path -eq 'data/flutter_assets/assets/new.webp' })
$index = [ordered]@{ schemaVersion=1; platform='windows'; edition='normal'; commit=$commit; runId=$run; package=$releasePackage; files=$files }
[IO.File]::WriteAllText($fixtureIndex,(ConvertTo-Json $index -Depth 6 -Compress),[Text.UTF8Encoding]::new($false))
$fixtureRelease = [pscustomobject]@{
  Commit=$commit; RunId=$run; Package=$releasePackage
  Manifest=[pscustomobject]@{sha256=(Get-OculumIncrementalFileDigest $fixtureIndex).ToLowerInvariant(); bytes=[IO.FileInfo]::new($fixtureIndex).Length}
}
$expected = Join-Path $suite "Oculum-normal-$run-aaaaaaaa"
$private = Join-Path $old 'data/unmanaged.txt'
$held = [IO.File]::Open($private,'CreateNew','Write','None')
$answers = [Collections.Generic.Queue[string]]::new()
try {
  $preview = Invoke-OculumIncrementalBootstrap -Executable $exe -DryRun
  if ($preview.downloadCount -ne 0 -or $preview.changedCount -ne 2 -or $preview.reusedFiles -ne $files.Count -or
      $preview.savedBytes -ne ($files | Measure-Object compressedBytes -Sum).Sum -or [IO.Directory]::Exists($expected)) {
    throw 'Preview did not account for the original files and trusted cache'
  }
  $answers.Enqueue('SI'); $answers.Enqueue('ANNULLA')
  Invoke-OculumIncrementalBootstrap -Executable $exe
  if ([IO.Directory]::Exists($expected)) { throw 'Cancellation created a new version' }
  $answers.Enqueue('SI'); $answers.Enqueue('SI')
  Invoke-OculumIncrementalBootstrap -Executable $exe
  foreach ($path in $runtime.Keys) {
    if ([IO.File]::ReadAllText((Join-Path $expected $path)) -cne $runtime[$path]) { throw "Incorrect file: $path" }
  }
  if ([IO.File]::Exists((Join-Path $expected 'data/unmanaged.txt')) -or
      [IO.File]::ReadAllText((Join-Path $old 'data/app.so')) -cne 'synthetic older app' -or
      [IO.File]::Exists((Join-Path $old 'data/flutter_assets/assets/new.webp'))) {
    throw 'The bridge touched the wrong folder'
  }
  $answers.Enqueue('SI'); $answers.Enqueue('SI')
  try { Invoke-OculumIncrementalBootstrap -Executable $exe; throw 'Destination replaced' }
  catch { if ($_.Exception.Message -notlike '*destinazione esiste*') { throw } }
  if (@(Get-ChildItem -LiteralPath $fixtureCache -Directory -Recurse -Filter 'incremental-runtime-*').Count) {
    throw 'The bridge retained its staging copy after cancellation, success or conflict'
  }
  Write-Host "PASS side-by-side installation, cancellation, reuse, unknown files, conflict and unchanged source in $suite"
} finally { $held.Dispose() }

# Run the driver using only pre-seeded cache objects. A release must remain
# pinned to the run and the exact manifest that produced the approved preview.
$work = Join-Path $suite 'offline-plan'
[void][IO.Directory]::CreateDirectory($work)
$core=Join-Path $work 'oculum_incremental_windows.ps1'
$driver=Join-Path $root 'assets/update/incremental_driver.ps1'
[IO.File]::Copy((Join-Path $root 'assets/update/oculum_incremental_windows.ps1'),$core)
$manifest=Join-Path $work 'incremental-target.json'
Save-OculumBootstrapManifest $fixtureRelease.Manifest $manifest
$configPath = Join-Path $work 'driver-config.json'
$config = [ordered]@{
  work=$work; executable=$exe; platform='windows'; edition='normal'; commit=$commit
  incrementalHelper=$core; incrementalHelperSha256=(Get-OculumIncrementalFileDigest $core).ToLowerInvariant()
  incrementalManifest=$manifest; incrementalManifestSha256=$fixtureRelease.Manifest.sha256
  incrementalPlan=Join-Path $work 'incremental-stage.json'
  incrementalRunId=$run; incrementalPackageUrl=$releasePackage.url
  incrementalPackageBytes=$releasePackage.bytes; incrementalPackageSha256=$releasePackage.sha256
}
Write-OculumBootstrapJson $configPath $config
& $driver -Mode Plan -ConfigPath $configPath
$index.runId=12345678902L
$index.package.url=$index.package.url.Replace('12345678901','12345678902')
Write-OculumBootstrapJson $manifest $index
$config.incrementalRunId=$index.runId
$config.incrementalPackageUrl=$index.package.url
$config.incrementalManifestSha256=(Get-OculumIncrementalFileDigest $manifest).ToLowerInvariant()
Write-OculumBootstrapJson $configPath $config
try {
    & $driver -Mode Stage -ConfigPath $configPath
    throw 'FAILED: stage accepted a different run despite same commit and cost'
} catch {
    if ($_.Exception.Message -notlike '*changed since the preview*') { throw }
}
if ([IO.File]::Exists($config.incrementalPlan)) { throw 'Unexpected receipt after run changed' }
Write-Host 'PASS new run refused after preview'

# Work in a fresh staging directory, preserving unknown or changed content.
$prepared = & $driver -Mode Plan -ConfigPath $configPath
$prepared = & $driver -Mode Stage -ConfigPath $configPath -BootstrapResult
$unknown = Join-Path $prepared.RuntimeRoot 'unexpected.txt'
[IO.File]::WriteAllText($unknown, 'unmanaged')
$owned = Join-Path $prepared.RuntimeRoot 'data/app.so'
$changed = Join-Path $prepared.RuntimeRoot 'data/flutter_assets/assets/new.webp'
[IO.File]::WriteAllText($changed, 'changed after staging')
Remove-OculumIncrementalScratch $prepared.Plan $prepared.RuntimeRoot $prepared.Plan.ChangedPaths
if ([IO.File]::Exists($owned) -or [IO.File]::ReadAllText($unknown) -cne 'unmanaged' -or
    [IO.File]::ReadAllText($changed) -cne 'changed after staging') { throw 'Unsafe staging cleanup' }
foreach ($row in $cacheSeed) {
  if (!(Test-OculumIncrementalFile (Join-Path $work "objects/$($row.sha256).bin") $row)) { throw 'Lost cache object' }
}
Write-Host 'PASS only created and unchanged temporary files removed'

# An old, verified asset moved to a new name. Nothing outside the two trusted
# indexes is inspected; a modified file remains local and is not reused.
$renameWork = Join-Path $suite 'rename'
$renameObjects = Join-Path $renameWork 'objects'
[void][IO.Directory]::CreateDirectory($renameObjects)
$oldIndex = Join-Path $renameWork 'prior.json'
$prior = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($fixtureIndex))
$prior.commit = 'b' * 40
$image = $prior.files | Where-Object path -eq 'data/flutter_assets/assets/new.webp'
$image.path = 'data/flutter_assets/assets/previous.webp'
$priorFile = Join-Path $old $image.path
[void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($priorFile))
[IO.File]::WriteAllText($priorFile, $runtime['data/flutter_assets/assets/new.webp'])
$app = $prior.files | Where-Object path -eq 'data/app.so'
[IO.File]::WriteAllText((Join-Path $renameObjects "$($app.sha256).bin"), $runtime['data/app.so'])
Write-OculumBootstrapJson $oldIndex $prior
$options = @{
  InstalledRoot = $old; WorkRoot = $renameWork; Edition = 'normal'
  TargetManifestPath = $manifest; TargetManifestSha256 = $config.incrementalManifestSha256
  SourceManifestPath = $oldIndex; SourceManifestSha256 = (Get-OculumIncrementalFileDigest $oldIndex)
}
$plan = Get-OculumIncrementalPlan @options
if ($plan.DownloadCount -or $plan.DownloadBytes -or $plan.RemoveCount -ne 1 -or
    $plan.Satisfied[$image.sha256] -ine $priorFile) { throw 'Verified rename downloaded again' }
$copy = New-OculumIncrementalStage -Plan $plan -ReadRange { throw 'Unexpected network request' }
if (!(Test-OculumIncrementalFile (Join-Path $copy.RuntimeRoot 'data/flutter_assets/assets/new.webp') $image) -or
    !(Test-OculumIncrementalFile $priorFile $image)) { throw 'Rename copy missing or old source changed' }
Remove-OculumIncrementalScratch $plan $copy.RuntimeRoot $plan.ChangedPaths
[IO.File]::WriteAllText($priorFile, 'modified locally')
$plan = Get-OculumIncrementalPlan @options
if ($plan.DownloadCount -ne 1 -or $plan.DownloadBytes -ne $image.compressedBytes -or $plan.RemoveCount -or
    $plan.Satisfied.ContainsKey($image.sha256)) { throw 'Changed local file must remain untouched' }
Write-Host 'PASS verified rename reused and modified source skipped'
