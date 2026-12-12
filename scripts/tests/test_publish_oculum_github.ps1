$ErrorActionPreference = 'Stop'
$global:oculumPublishTestCommands = [Collections.Generic.List[string]]::new()
$global:oculumPublishTestFail = ''
function python {
  $global:oculumPublishTestCommands.Add("python $($args -join ' ')")
  $global:LASTEXITCODE = [int]($global:oculumPublishTestFail -eq 'gate')
}
function Start-Sleep { throw 'Mock found no matching run' }
function gh {
  param([Parameter(ValueFromRemainingArguments = $true)][string[]]$CommandArgs)
  $global:oculumPublishTestCommands.Add(($CommandArgs -join ' '))
  $global:LASTEXITCODE = 0
  if ($CommandArgs[0] -eq 'api') { return '{"sha":"verified-source"}' }
  if ($CommandArgs[0] -eq 'run' -and $CommandArgs[1] -eq 'list') {
    $workflow = $CommandArgs[[array]::IndexOf($CommandArgs, '--workflow') + 1]
    switch ($workflow) {
      'build_distribution.yml' { $id = 42; $title = 'Build distribution main @ verified-source' }
      'release_qa.yml' { $id = 43; $title = 'Release QA verified-source build 42' }
      'public_downloads.yml' { $id = 44; $title = 'Publish public downloads build 42' }
      'play_web.yml' { $id = 45; $title = 'Play Oculum build 42' }
      default { throw "Unexpected workflow $workflow" }
    }
    $now = [DateTimeOffset]::UtcNow
    $run = @{databaseId = $id; headSha = 'verified-source'; createdAt = $now.ToString('o')
      displayTitle = $title; url = "https://example.invalid/run/$id"}
    if ($id -ne 42) {
      # A more recent run of the same commit but for a different build is unrelated.
      $decoy = @{databaseId = 99; headSha = 'verified-source'; createdAt = $now.AddSeconds(5).ToString('o')
        displayTitle = $title.Replace('build 42', 'build 41'); url = 'https://example.invalid/run/99'}
      if ($id -eq 43 -and $global:oculumPublishTestFail -eq 'missing') { return ($decoy | ConvertTo-Json -Compress) }
      return (@($decoy, $run) | ConvertTo-Json -Compress)
    }
    return ($run | ConvertTo-Json -Compress)
  }
  if ($CommandArgs[0] -eq 'run' -and $CommandArgs[1] -eq 'watch' -and $CommandArgs[2] -eq $global:oculumPublishTestFail) {
    $global:LASTEXITCODE = 1
  }
}
$publisher = Join-Path (Split-Path $PSScriptRoot -Parent) 'publish_oculum_github.ps1'
& $publisher
if (@($global:oculumPublishTestCommands | Where-Object { $_ -like 'workflow run *' }).Count -ne 3) { throw 'Expected distribution, publication and Pages workflows' }
if (!($global:oculumPublishTestCommands | Where-Object { $_ -like '*public_downloads.yml*run_id=42*' })) { throw 'Publication must use the exact verified distribution run' }
if (!($global:oculumPublishTestCommands | Where-Object { $_ -like 'workflow run play_web.yml *source_run_id=42' })) { throw 'Pages must use the exact verified distribution run' }
$ordered = ($global:oculumPublishTestCommands | Where-Object { $_ -match '^(run watch|python |workflow run)' }) -join '|'
if ($ordered -notlike '*run watch 42 *--exit-status|run watch 43 *--exit-status|python -B scripts/oculum_release_gate.py publication *--source-run-id 42 --sha verified-source --require-latest|workflow run public_downloads.yml *|run watch 44 *--exit-status|workflow run play_web.yml *|run watch 45 *--exit-status') {
  throw "Wrong order or identity for watched workflows and gate: $ordered"
}
foreach ($failure in @('42', '43', 'missing', 'gate', '44')) {
  $global:oculumPublishTestCommands.Clear()
  $global:oculumPublishTestFail = $failure
  $failed = $false
  try { & $publisher } catch { $failed = $true }
  if (!$failed) { throw "Failure $failure must throw" }
  $expectedDispatches = if ($failure -eq '44') { 2 } else { 1 }
  if (@($global:oculumPublishTestCommands | Where-Object { $_ -like 'workflow run *' }).Count -ne $expectedDispatches) {
    throw "Failure $failure must prevent subsequent publication"
  }
}
Write-Host 'PASS: exact build, automatic QA, gate, publication and Pages binding. No real GitHub commands executed.'
# The negative case intentionally leaves the mock's native exit status at 1.
# GitHub's pwsh wrapper forwards LASTEXITCODE, so successful assertions must
# reset that status after confirming that publication was correctly stopped.
$global:LASTEXITCODE = 0
exit 0
