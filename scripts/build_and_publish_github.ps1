param([string]$Repository = 'Mich369/Oculum')
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Set-Location -LiteralPath ([IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..')))
function Invoke-Gh([string[]]$Arguments) {
  $result = & gh @Arguments
  if ($LASTEXITCODE -ne 0) { throw "gh failed: $($Arguments[0])" }
  return $result
}
$dirty = @(& git status --porcelain -- lib assets android windows macos linux web test scripts supabase .github docs pubspec.yaml pubspec.lock)
if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect Git status' }
if ($dirty.Count -gt 0) { throw 'Ci sono modifiche locali non committate. Committale prima: GitHub costruisce soltanto i commit inviati.' }
$branch = (& git branch --show-current).Trim()
if ($LASTEXITCODE -ne 0 -or $branch -cne 'main' -or $Repository -cne 'Mich369/Oculum') {
  throw 'La pubblicazione richiede il ramo main di Mich369/Oculum.'
}
$targets = @(& git remote get-url --push --all origin)
if ($LASTEXITCODE -ne 0 -or $targets.Count -ne 1 -or
    $targets[0] -cnotmatch '^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)Mich369/Oculum(\.git)?$') {
  throw 'Destinazione di pubblicazione non valida.'
}
$policy = Get-Content -LiteralPath 'docs/rinascita/STATO-RINASCITA.json' -Raw | ConvertFrom-Json
if ($policy.schemaVersion -ne 1 -or $policy.scope -cne 'oculum-normal' -or
    $policy.releaseHold -isnot [bool] -or $policy.releaseHold) {
  throw 'Pubblicazione sospesa. Nessun invio a GitHub.'
}
$commit = (& git rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $commit -cnotmatch '^[0-9a-f]{40}$') { throw 'Commit non valido' }
& git push origin "$($commit):refs/heads/main"
if ($LASTEXITCODE -ne 0) { throw 'Push non riuscito' }

# A push already triggers Build distribution. Never dispatch a duplicate.
$build = $null
for ($attempt=0; $attempt -lt 24; $attempt++) {
  $runs = (Invoke-Gh @('run','list','--repo',$Repository,'--workflow','build_distribution.yml',
      '--event','push','--branch',$branch,'--commit',$commit,
      '--json','databaseId,headSha,headBranch,event') | Out-String) | ConvertFrom-Json
  $build = $runs | Where-Object {
    $null -ne $_ -and $_.headSha -ceq $commit -and $_.headBranch -ceq $branch -and $_.event -ceq 'push' -and
      "$($_.databaseId)" -match '^[1-9][0-9]*$'
  } | Sort-Object { [long]$_.databaseId } -Descending | Select-Object -First 1
  if ($build) { break }
  if ($attempt -lt 23) { Start-Sleep -Seconds 5 }
}
if (!$build) { throw "Nessuna build push trovata per $commit. Controlla Actions prima di riprovare." }
Write-Host "Attendo https://github.com/$Repository/actions/runs/$($build.databaseId)"
Invoke-Gh @('run','watch',"$($build.databaseId)",'--repo',$Repository,'--exit-status') | Out-Host
Write-Host 'Build riuscita. Il catalogo pubblico richiede anche il superamento dei controlli di rilascio.'
$matching = $null
$deadline = [DateTimeOffset]::UtcNow.AddMinutes(35)
while ([DateTimeOffset]::UtcNow -lt $deadline) {
  try {
    $release = (Invoke-Gh @('api',"repos/$Repository/releases/tags/oculum-downloads") | Out-String) | ConvertFrom-Json
    $markers = [regex]::Matches([string]$release.body, '<!-- OCULUM_DOWNLOADS:(.*?) -->', [Text.RegularExpressions.RegexOptions]::Singleline)
    if ($release.draft -eq $false -and $release.prerelease -eq $false -and $markers.Count -eq 1) {
      $catalog = $markers[0].Groups[1].Value | ConvertFrom-Json
      $groups = @($catalog.PSObject.Properties.Value | Where-Object { $_.workflow -ceq 'Build distribution' })
      if ($groups.Count -eq 1 -and "$($groups[0].runId)" -ceq "$($build.databaseId)" -and
          $groups[0].commit -ceq $commit) {
        $matching = $groups[0]
        break
      }
    }
  } catch {
    Write-Host 'La pagina pubblica non e ancora aggiornata; ritento.'
  }
  Start-Sleep -Seconds 20
}
if ($null -eq $matching -or @($matching.artifacts).Count -eq 0) {
  throw 'Build riuscita ma pubblicazione automatica non verificata. Controlla l azione Publish public downloads.'
}
$required = @('Oculum-Windows','Oculum-Windows-Folder','Oculum-macOS','Oculum-iOS-unsigned',
  'Oculum-Linux','Oculum-Android','Oculum-Android-AAB','Oculum-Web','Oculum-UI-Catture','Oculum-Verifica-Mostri')
$base = "https://github.com/$Repository/releases/download/oculum-build-$($build.databaseId)"
if (@($matching.artifacts).Count -ne $required.Count) { throw 'Catalogo download incompleto o inatteso.' }
foreach ($name in $required) {
  $entries = @($matching.artifacts | Where-Object { $_.name -ceq $name })
  if ($entries.Count -ne 1 -or $entries[0].url -cne "$base/$name.zip" -or
      [long]$entries[0].bytes -le 0 -or [long]$entries[0].bytes -ge 2GB -or
      $entries[0].sha256 -cnotmatch '^sha256:[0-9a-f]{64}$') {
    throw "Manifest download non valido per $name"
  }
}
Write-Host "Build e download aggiornati per $commit"
Write-Host "https://github.com/$Repository/releases/tag/oculum-downloads"
