<#
.SYNOPSIS
  Prepara una copia separata di Oculum dal catalogo GitHub ufficiale.
.EXAMPLE
  .\Oculum-Aggiornamento-Incrementale.ps1 -Executable 'C:\Oculum\oculum.exe' -DryRun
.EXAMPLE
  .\Oculum-Aggiornamento-Incrementale.ps1 -Executable 'C:\Oculum Test\Oculum-Test.exe'
#>
[CmdletBinding()]
param(
  [string]$Executable,
  [string]$CurrentCommit,
  [switch]$DryRun
)

function Open-OculumBootstrapResponse([Uri]$Url, [bool]$ReleaseAsset) {
  for ($redirect = 0; $redirect -lt 5; $redirect++) {
    $allowed = if ($ReleaseAsset) {
      @('github.com', 'release-assets.githubusercontent.com', 'objects.githubusercontent.com')
    } else { @('api.github.com') }
    if (!$Url.IsAbsoluteUri -or $Url.Scheme -cne 'https' -or $Url.Port -ne 443 -or
        $Url.UserInfo -or $Url.Fragment -or $Url.Host -cnotin $allowed) {
      throw 'Indirizzo GitHub non attendibile.'
    }
    $request = [Net.HttpWebRequest]::Create($Url)
    $request.UserAgent = 'Oculum-Incremental-Windows'
    $request.AllowAutoRedirect = $false
    $request.AutomaticDecompression = [Net.DecompressionMethods]::None
    $request.Timeout = 30000
    $request.ReadWriteTimeout = 30000
    if (!$ReleaseAsset) { $request.Accept = 'application/vnd.github+json' }
    $response = $request.GetResponse()
    if ([int]$response.StatusCode -eq 200 -and
        (!$response.ContentEncoding -or $response.ContentEncoding -ieq 'identity')) {
      return $response
    }
    try {
      if (!$ReleaseAsset -or [int]$response.StatusCode -notin @(301,302,303,307,308)) {
        throw 'Risposta GitHub inattesa.'
      }
      $Url = [Uri]::new($Url, $response.Headers['Location'])
    } finally { $response.Dispose() }
  }
  throw 'Troppi reindirizzamenti da GitHub.'
}

function Read-OculumBootstrapApi([string]$Endpoint) {
  $response = Open-OculumBootstrapResponse ([Uri]("https://api.github.com/repos/Mich369/Oculum/$Endpoint")) $false
  try {
    if ($response.ContentLength -gt 2MB) { throw 'Metadati GitHub troppo grandi.' }
    $body = [IO.MemoryStream]::new()
    try {
      $source = $response.GetResponseStream()
      $buffer = [byte[]]::new(32768)
      while (($count = $source.Read($buffer, 0, $buffer.Length)) -gt 0) {
        if ($body.Length + $count -gt 2MB) { throw 'Metadati GitHub troppo grandi.' }
        $body.Write($buffer, 0, $count)
      }
      return ConvertFrom-Json -InputObject ([Text.UTF8Encoding]::new($false, $true).GetString($body.ToArray()))
    } finally { $body.Dispose() }
  } finally { $response.Dispose() }
}

function Get-OculumBootstrapReleaseAsset($Release, [string]$Tag, [string]$Name, [long]$Limit) {
  $expected = "https://github.com/Mich369/Oculum/releases/download/$Tag/$Name"
  $assets = @($Release.assets | Where-Object { $_.name -ceq $Name })
  if ($assets.Count -ne 1) { throw "Asset ufficiale mancante o ambiguo: $Name" }
  $item = $assets[0]
  if ($item.state -cne 'uploaded' -or $item.browser_download_url -cne $expected -or
      !(Test-OculumIncrementalInteger $item.size) -or $item.size -eq 0 -or
      $item.size -gt $Limit -or $item.digest -isnot [string] -or
      $item.digest -cnotmatch '^sha256:[a-f0-9]{64}$') {
    throw "Metadati ufficiali non validi: $Name"
  }
  return [pscustomobject]@{ url = $expected; bytes = $item.size; sha256 = $item.digest.Substring(7) }
}

function Get-OculumBootstrapLatest([string]$Edition) {
  $channel = Read-OculumBootstrapApi 'releases/tags/oculum-downloads'
  if ($channel.tag_name -cne 'oculum-downloads' -or $channel.draft -ne $false -or $channel.prerelease -ne $false) {
    throw 'Canale pubblico Oculum non disponibile.'
  }
  $catalogs = [regex]::Matches([string]$channel.body, '(?s)<!-- OCULUM_DOWNLOADS:(.*?) -->')
  if ($catalogs.Count -ne 1) { throw 'Catalogo degli aggiornamenti non valido.' }
  $catalog = ConvertFrom-Json -InputObject $catalogs[0].Groups[1].Value
  $builds = @($catalog.PSObject.Properties.Value | Where-Object { $_.workflow -ceq 'Build distribution' })
  if ($builds.Count -ne 1) { throw 'Il catalogo non individua una build pubblica univoca.' }
  $build = $builds[0]
  if (!(Test-OculumIncrementalInteger $build.runId) -or $build.runId -eq 0 -or
      $build.commit -isnot [string] -or $build.commit -cnotmatch '^[a-f0-9]{40}$') {
    throw 'Commit GitHub del catalogo non valido.'
  }

  $artifact = if ($Edition -eq 'test') { 'Oculum-Test-Windows' } else { 'Oculum-Windows' }
  $entry = @($build.incremental | Where-Object { $_.artifact -ceq $artifact -and $_.edition -ceq $Edition })
  if ($entry.Count -ne 1) { throw 'Il catalogo non offre ancora un aggiornamento incrementale per questa edizione.' }
  $archives = @($build.artifacts | Where-Object { $_.name -ceq "$artifact-Folder" })
  if ($archives.Count -ne 1) { throw 'Il catalogo non identifica il pacchetto Windows corrispondente.' }

  $tag = "oculum-build-$($build.runId)"
  $release = Read-OculumBootstrapApi "releases/tags/$tag"
  # The stable channel points to verified archives under versioned prerelease tags.
  if ($release.tag_name -cne $tag -or $release.target_commitish -cne $build.commit -or
      $release.draft -ne $false) {
    throw 'La release GitHub non corrisponde al commit del catalogo.'
  }
  $manifest = Get-OculumBootstrapReleaseAsset $release $tag "$artifact-Incrementale.json" 12MB
  $package = Get-OculumBootstrapReleaseAsset $release $tag "$artifact-Folder.zip" 2GB
  foreach ($pair in @(
    @{ published = $manifest; listed = $entry[0] },
    @{ published = $package; listed = $archives[0] }
  )) {
    if ($pair.published.url -cne $pair.listed.url -or
        !(Test-OculumIncrementalInteger $pair.listed.bytes) -or
        $pair.published.bytes -ne $pair.listed.bytes -or
        "sha256:$($pair.published.sha256)" -cne $pair.listed.sha256) {
      throw 'Dimensione, impronta o URL non corrispondono al catalogo.'
    }
  }
  return [pscustomobject]@{
    Commit = $build.commit; RunId = $build.runId; Manifest = $manifest; Package = $package
  }
}

function Find-OculumBootstrapPrevious([string]$Commit, [string]$Edition, [long]$BeforeRun) {
  if (!$Commit) { return }
  $runs = Read-OculumBootstrapApi (
    'actions/workflows/build_distribution.yml/runs?head_sha=' + $Commit + '&branch=main&status=success&per_page=5'
  )
  $artifact = if ($Edition -eq 'test') { 'Oculum-Test-Windows' } else { 'Oculum-Windows' }
  foreach ($build in @($runs.workflow_runs | Select-Object -First 5)) {
    if (!(Test-OculumIncrementalInteger $build.id) -or $build.id -eq 0 -or
        $build.id -ge $BeforeRun -or $build.head_sha -cne $Commit -or
        $build.head_branch -cne 'main' -or $build.conclusion -cne 'success') { continue }
    $tag = "oculum-build-$($build.id)"
    try {
      $release = Read-OculumBootstrapApi "releases/tags/$tag"
      if ($release.tag_name -cne $tag -or $release.target_commitish -cne $Commit -or
          $release.draft -ne $false) { continue }
      return Get-OculumBootstrapReleaseAsset $release $tag "$artifact-Incrementale.json" 12MB
    } catch {
      # A historical index is optional. Only a verified one grants removals.
      continue
    }
  }
}

function Save-OculumBootstrapManifest($Asset, [string]$Destination) {
  Assert-OculumIncrementalOrdinaryPath $Destination
  if (Test-OculumIncrementalFile $Destination $Asset) { return }
  $temporary = "$Destination-$([Guid]::NewGuid().ToString('N')).partial"
  Assert-OculumIncrementalOrdinaryPath $temporary
  $response = Open-OculumBootstrapResponse ([Uri]$Asset.url) $true
  try {
    if ($response.ContentLength -ge 0 -and $response.ContentLength -ne $Asset.bytes) {
      throw 'Il manifesto GitHub ha una dimensione inattesa.'
    }
    $writer = [IO.File]::Open($temporary, 'CreateNew', 'Write', 'None')
    try { Copy-OculumIncrementalExactBytes $response.GetResponseStream() $writer $Asset.bytes }
    finally { $writer.Dispose() }
    if (!(Test-OculumIncrementalFile $temporary $Asset)) { throw 'Il manifesto non coincide con lo SHA-256 pubblicato.' }
    if ([IO.File]::Exists($Destination)) { [IO.File]::Delete($Destination) }
    [IO.File]::Move($temporary, $Destination)
  } finally {
    $response.Dispose()
    [IO.File]::Delete($temporary)
  }
}

function Get-OculumBootstrapCache {
  # path_provider_windows takes LocalAppData and appends CompanyName/ProductName
  # from Windows VERSIONINFO. Runner.rc uses the same values in both editions.
  $local = [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)
  if (!$local) { throw 'Cartella LocalAppData non disponibile.' }
  return [IO.Path]::Combine($local, 'com.example', 'oculum')
}

function Write-OculumBootstrapJson([string]$Path, $Value) {
  Assert-OculumIncrementalOrdinaryPath $Path
  $json = ConvertTo-Json -InputObject $Value -Depth 8 -Compress
  $temporary = "$Path-$([Guid]::NewGuid().ToString('N')).tmp"
  $previous = "$temporary.previous"
  Assert-OculumIncrementalOrdinaryPath $temporary
  try {
    [IO.File]::WriteAllText($temporary, $json, [Text.UTF8Encoding]::new($false))
    if ([IO.File]::Exists($Path)) { [IO.File]::Replace($temporary, $Path, $previous) }
    else { [IO.File]::Move($temporary, $Path) }
  } finally {
    [IO.File]::Delete($temporary)
    [IO.File]::Delete($previous)
  }
}

function New-OculumBootstrapCopy {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)][string]$Installed,
    [Parameter(Mandatory = $true)][string]$Staged,
    [Parameter(Mandatory = $true)][string]$ManifestPath,
    [Parameter(Mandatory = $true)]$Release,
    [Parameter(Mandatory = $true)][ValidateSet('normal','test')][string]$Edition
  )
  # A manually supplied commit cannot prove ownership of every local file.
  # Build a new tree from the indexed members only, even when an old index exists.
  $installed = [IO.Path]::GetFullPath($Installed).TrimEnd([char[]]'\/')
  $staged = [IO.Path]::GetFullPath($Staged)
  foreach ($root in @($installed, $staged)) {
    Assert-OculumIncrementalOrdinaryPath $root
    if (![IO.Directory]::Exists($root)) { throw 'Cartella di origine non trovata.' }
  }
  $parent = [IO.Path]::GetDirectoryName($installed)
  if (!$parent) { throw 'Scegli una cartella diversa dalla radice del disco.' }
  $index = Read-OculumIncrementalManifest $ManifestPath $Release.Manifest.sha256 $Edition
  $target = $index.Value
  if ($target.commit -cne $Release.Commit -or $target.runId -ne $Release.RunId -or
      $target.package.url -cne $Release.Package.url -or $target.package.bytes -ne $Release.Package.bytes -or
      $target.package.sha256 -cne $Release.Package.sha256) { throw 'Versione diversa da quella confermata.' }
  $name = "Oculum-$Edition-$($target.runId)-$($target.commit.Substring(0,8))"
  $destination = Get-OculumIncrementalChild $parent $name
  if ([IO.Directory]::Exists($destination) -or [IO.File]::Exists($destination)) {
    throw 'La destinazione esiste gia. Nessun file e stato sostituito.'
  }
  $size = 0L
  foreach ($file in $target.files) { $size += $file.bytes }
  if ([IO.DriveInfo]::new([IO.Path]::GetPathRoot($parent)).AvailableFreeSpace -lt $size + 128MB) {
    throw 'Spazio libero insufficiente per la nuova versione.'
  }
  $scratch = Get-OculumIncrementalChild $parent ('.oculum-copy-' + [Guid]::NewGuid().ToString('N').Substring(0,16))
  if (Test-Path -LiteralPath $scratch) { throw 'Cartella temporanea occupata.' }
  [void][IO.Directory]::CreateDirectory($scratch)
  Assert-OculumIncrementalOrdinaryPath $scratch
  $copied = [Collections.Generic.List[string]]::new()
  $folders = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  $complete = $false
  try {
    foreach ($file in $target.files) {
      $src = Get-OculumIncrementalChild $staged $file.path
      if (![IO.File]::Exists($src)) { $src = Get-OculumIncrementalChild $installed $file.path }
      if (!(Test-OculumIncrementalFile $src $file)) { throw "File non verificato: $($file.path)" }
      $dst = Get-OculumIncrementalChild $scratch $file.path
      $dir = [IO.Path]::GetDirectoryName($dst)
      for ($p = $dir; $p -and $p -ine $scratch; $p = [IO.Path]::GetDirectoryName($p)) {
        [void]$folders.Add($p)
      }
      [void][IO.Directory]::CreateDirectory($dir)
      Assert-OculumIncrementalOrdinaryPath $dir
      [IO.File]::Copy($src, $dst, $false)
      $copied.Add($dst)
    }
    foreach ($file in $target.files) {
      if (!(Test-OculumIncrementalFile (Get-OculumIncrementalChild $scratch $file.path) $file)) {
        throw "Copia non verificata: $($file.path)"
      }
    }
    Get-OculumIncrementalStageEntries $scratch | ForEach-Object {
      if (($_.IsDirectory -and !$folders.Contains((Get-OculumIncrementalChild $scratch $_.Path))) -or
          (!$_.IsDirectory -and !$index.Files.ContainsKey($_.Path))) {
        throw 'Elemento inatteso nella copia preparata.'
      }
    }
    Assert-OculumIncrementalOrdinaryPath $destination
    Assert-OculumIncrementalOrdinaryPath $scratch
    [IO.Directory]::Move($scratch, $destination)
    $complete = $true
    return $destination
  } finally {
    # Never recursively remove a directory that may now hold unrelated files.
    if (!$complete) {
      foreach ($p in $copied) {
        try { Assert-OculumIncrementalOrdinaryPath $p; [IO.File]::Delete($p) } catch { }
      }
      foreach ($p in @($folders | Sort-Object Length -Descending) + @($scratch)) {
        try { Assert-OculumIncrementalOrdinaryPath $p; [IO.Directory]::Delete($p, $false) } catch { }
      }
    }
  }
}

function Invoke-OculumIncrementalBootstrap {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)][string]$Executable,
    [string]$CurrentCommit,
    [switch]$DryRun
  )
  $ErrorActionPreference = 'Stop'
  if ($CurrentCommit -and $CurrentCommit -cnotmatch '^[a-f0-9]{40}$') { throw 'CurrentCommit richiede lo SHA completo in minuscolo.' }
  $resolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Executable)
  $name = [IO.Path]::GetFileName($resolved)
  $edition = switch ($name.ToLowerInvariant()) {
    'oculum.exe' { 'normal' }
    'oculum-test.exe' { 'test' }
    default { throw 'Indica oculum.exe oppure Oculum-Test.exe.' }
  }
  if (![IO.File]::Exists($resolved)) { throw 'Eseguibile selezionato non trovato.' }
  $coreBundled = Join-Path $PSScriptRoot 'oculum_incremental_windows.ps1'
  $driver = Join-Path $PSScriptRoot 'incremental_driver.ps1'
  for ($directory = $PSScriptRoot; $directory; $directory = [IO.Path]::GetDirectoryName($directory)) {
    if ([IO.File]::GetAttributes($directory) -band [IO.FileAttributes]::ReparsePoint) {
      throw 'Il pacchetto locale non puo essere avviato da una cartella collegata.'
    }
  }
  foreach ($localScript in @($coreBundled, $driver)) {
    $item = Get-Item -LiteralPath $localScript -Force -ErrorAction Stop
    if ($item.PSIsContainer -or $item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
      throw 'Servono gli helper locali originali del pacchetto.'
    }
  }
  . $coreBundled
  foreach ($localScript in @($coreBundled, $driver)) { Assert-OculumIncrementalOrdinaryPath $localScript }
  Assert-OculumIncrementalOrdinaryPath $resolved
  $release = Get-OculumBootstrapLatest $edition
  if ($CurrentCommit -and $CurrentCommit -cne $release.Commit) {
    $comparison = Read-OculumBootstrapApi "compare/${CurrentCommit}...$($release.Commit)"
    if ($comparison.status -cne 'ahead') {
      throw 'La release pubblicata non e un aggiornamento della versione installata indicata.'
    }
  }
  $cache = [IO.Path]::GetFullPath((Get-OculumBootstrapCache))
  Assert-OculumIncrementalOrdinaryPath $cache
  [void][IO.Directory]::CreateDirectory($cache)
  $context = [Text.Encoding]::UTF8.GetBytes("$($resolved.ToLowerInvariant())|${edition}|$($release.Manifest.sha256)")
  $hasher = [Security.Cryptography.SHA256]::Create()
  try { $id = [BitConverter]::ToString($hasher.ComputeHash($context)).Replace('-', '').Substring(0, 24).ToLowerInvariant() }
  finally { $hasher.Dispose() }
  $work = Get-OculumIncrementalChild $cache "oculum-update-$($release.RunId)-$edition-$id"
  [void][IO.Directory]::CreateDirectory($work)
  $prepared = $null
  $lock = [IO.File]::Open((Get-OculumIncrementalChild $work 'bootstrap.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
  try {
    $core = Get-OculumIncrementalChild $work 'oculum_incremental_windows.ps1'
    $manifest = Get-OculumIncrementalChild $work 'incremental-target.json'
    $config = [ordered]@{
      work = $work; executable = $resolved; platform = 'windows'; edition = $edition; commit = $release.Commit
      incrementalHelper = $core; incrementalHelperSha256 = (Get-OculumIncrementalFileDigest $coreBundled).ToLowerInvariant()
      incrementalManifest = $manifest; incrementalManifestSha256 = $release.Manifest.sha256
      incrementalPlan = Get-OculumIncrementalChild $work 'incremental-stage.json'
      incrementalRunId = $release.RunId; incrementalPackageUrl = $release.Package.url
      incrementalPackageBytes = $release.Package.bytes; incrementalPackageSha256 = $release.Package.sha256
    }
    [IO.File]::Copy($coreBundled, $core, $true)
    Save-OculumBootstrapManifest $release.Manifest $manifest
    if ($CurrentCommit -and $CurrentCommit -cne $release.Commit) {
      try {
        $previous = Find-OculumBootstrapPrevious $CurrentCommit $edition $release.RunId
        if (!$previous) { throw 'Indice precedente non trovato.' }
        $source = Get-OculumIncrementalChild $work 'incremental-source.json'
        Save-OculumBootstrapManifest $previous $source
        $sourceRelease = Read-OculumIncrementalManifest $source $previous.sha256 $edition
        if ($sourceRelease.Value.commit -cne $CurrentCommit -or $sourceRelease.Value.runId -ge $release.RunId) {
          throw 'Indice della versione di partenza non corrispondente.'
        }
        $config.incrementalSourceManifest = $source
        $config.incrementalSourceManifestSha256 = $previous.sha256
        $config.incrementalSourceCommit = $CurrentCommit
      } catch {
        Write-Host 'Indice della versione di partenza non disponibile. I file obsoleti restano al loro posto.'
      }
    }
    $attempt = [Guid]::NewGuid().ToString('N')
    $configPath = Get-OculumIncrementalChild $work "bootstrap-preview-$attempt.json"
    Write-OculumBootstrapJson $configPath $config
    & $driver -Mode Plan -ConfigPath $configPath
    $previewPath = Get-OculumIncrementalChild $work 'incremental-preview.json'
    $preview = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($previewPath))
    if ($preview.commit -cne $release.Commit -or $preview.edition -cne $edition -or
        !(Test-OculumIncrementalInteger $preview.downloadCount) -or
        !(Test-OculumIncrementalInteger $preview.downloadBytes) -or
        !(Test-OculumIncrementalInteger $preview.reusedFiles) -or
        !(Test-OculumIncrementalInteger $preview.savedBytes) -or
        !(Test-OculumIncrementalInteger $preview.changedCount) -or
        !(Test-OculumIncrementalInteger $preview.removeCount)) {
      throw 'Anteprima non valida.'
    }
    $megabytes = $preview.downloadBytes / 1000000
    Write-Host ("Build {0} ({1}) - {2} file da aggiornare, {3} richieste per {4:N2} MB ({5:N0} byte), {6} file obsoleti verificati." -f `
      $release.Commit.Substring(0, 12), $edition, $preview.changedCount, $preview.downloadCount, $megabytes, $preview.downloadBytes, $preview.removeCount)
    Write-Host ("File riutilizzabili: {0}. Download risparmiato: {1:N2} MiB. La vecchia cartella resta intatta." -f `
      $preview.reusedFiles, ($preview.savedBytes / 1MB))
    if ($DryRun -or $preview.changedCount -eq 0) {
      return $preview
    }
    if ((Read-Host 'Scaricare e preparare questi file? Digita SI per confermare') -ine 'SI') { return }
    $prepared = & $driver -Mode Stage -ConfigPath $configPath -BootstrapResult
    $receipt = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($config.incrementalPlan))
    if ($receipt.runtimeDirectoryName -cnotmatch '^incremental-runtime-[a-f0-9]{32}$') {
      throw 'Cartella preparata non valida.'
    }
    $config.incrementalRuntime = Get-OculumIncrementalChild $work $receipt.runtimeDirectoryName
    if ($config.incrementalRuntime -ine $prepared.RuntimeRoot -or
        $receipt.commit -cne $release.Commit -or $receipt.runId -ne $release.RunId -or
        $receipt.edition -cne $edition -or $receipt.manifestSha256 -cne $release.Manifest.sha256) {
      throw 'Preparazione non coerente con la versione scelta.'
    }
    Write-Host 'I file locali restano nella vecchia cartella. Chiudi il gioco prima di usare la nuova copia.'
    if ((Read-Host 'Digita SI per creare una nuova versione affiancata') -ine 'SI') { return }
    $path = New-OculumBootstrapCopy -Installed ([IO.Path]::GetDirectoryName($resolved)) `
      -Staged $config.incrementalRuntime -ManifestPath $manifest -Release $release -Edition $edition
    Write-Host "Versione verificata pronta in $path"
  } finally {
    try {
      if ($prepared) {
        Remove-OculumIncrementalScratch $prepared.Plan $prepared.RuntimeRoot $prepared.Plan.ChangedPaths
      }
    } finally { $lock.Dispose() }
  }
}

if ($MyInvocation.InvocationName -ne '.') {
  if (!$Executable) { throw 'Specificare -Executable con il percorso di oculum.exe o Oculum-Test.exe.' }
  Invoke-OculumIncrementalBootstrap -Executable $Executable -CurrentCommit $CurrentCommit -DryRun:$DryRun
}
