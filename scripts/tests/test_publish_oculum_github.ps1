$ErrorActionPreference = 'Stop'
$global:oculumPublishTestCommands = [Collections.Generic.List[string]]::new()
$global:oculumPublishTestFail = ''
$global:oculumPublishTestSleeps = 0

function python {
  $global:oculumPublishTestCommands.Add("python $($args -join ' ')")
  $global:LASTEXITCODE = [int]($global:oculumPublishTestFail -eq 'gate')
}
function Start-Sleep([int]$Seconds) {
  $global:oculumPublishTestSleeps++
  if ($Seconds -ne 5 -or $global:oculumPublishTestSleeps -gt 59) { throw 'Unexpected polling delay or exceeded budget' }
}
function gh {
  param([Parameter(ValueFromRemainingArguments = $true)][string[]]$CommandArgs)
  $global:oculumPublishTestCommands.Add(($CommandArgs -join ' '))
  $global:LASTEXITCODE = 0
  $failureMode = $global:oculumPublishTestFail
  $repository = 'Mich369/Oculum'
  if ($CommandArgs[0] -eq '--version') {
    switch ($failureMode) {
      'old-cli' { return 'gh version 2.86.0 (2026-01-01)' }
      'unknown-cli' { return 'gh version development' }
      'prerelease-cli' { return 'gh version 2.87.0-rc.1' }
      'version-error' { $global:LASTEXITCODE = 1; return 'gh version 2.102.0' }
      'fresh' { return 'gh version 2.87.0 (2026-01-01)' }
    }
    return @('gh version 2.102.0 (2026-09-30)', 'https://github.com/cli/cli/releases/tag/v2.102.0')
  }
  if ($CommandArgs[0] -eq 'auth') { return }
  if ($CommandArgs[0] -eq 'api') {
    if ($CommandArgs[1] -eq "repos/$repository/commits/main") { return '{"sha":"verified-source"}' }
    $id = $CommandArgs[1].Split('/')[-1]
    if ($CommandArgs[1] -ne "repos/$repository/actions/runs/$id") { throw 'Unexpected API endpoint' }
    switch ($id) {
      '42' { $workflow = 'build_distribution.yml'; $title = 'Build distribution main @ verified-source' }
      '44' { $workflow = 'public_downloads.yml'; $title = 'Publish public downloads build 42' }
      '45' { $workflow = 'play_web.yml'; $title = 'Play Oculum build 42' }
      default { throw "Unexpected run $id" }
    }
    $run = @{id = [long]$id; path = ".github/workflows/$workflow"; display_title = $title
      head_sha = 'verified-source'; head_branch = 'main'; head_repository = @{full_name = $repository}
      event = 'workflow_dispatch'; status = 'completed'; conclusion = 'success'}
    if ($id -eq '42') {
      switch ($failureMode) {
        'resume' { $run.event = 'push' }
        'old' { $run.head_sha = 'different' }
        'wrong-workflow' { $run.path = '.github/workflows/play_web.yml' }
        'untrusted' { $run.event = 'pull_request' }
        'incomplete' { $run.status = 'in_progress' }
        'failed' { $run.conclusion = 'failure' }
      }
    }
    if ($id -eq '45' -and $failureMode -eq 'wrong-title') { $run.display_title = 'Play Oculum build 41' }
    return ($run | ConvertTo-Json -Compress)
  }
  if ($CommandArgs[0] -eq 'workflow' -and $CommandArgs[1] -eq 'run') {
    switch ($CommandArgs[2]) {
      'build_distribution.yml' { $id = 42 }
      'public_downloads.yml' { $id = 44 }
      'play_web.yml' { $id = 45 }
      default { throw 'Unexpected dispatch' }
    }
    if ($failureMode -in @('no-url','old-cli')) { return }
    if ($failureMode -eq 'foreign-url') { return "https://github.com/other/Oculum/actions/runs/$id" }
    if ($failureMode -eq 'ambiguous') { Write-Output "https://github.com/$repository/actions/runs/99" }
    return "https://github.com/$repository/actions/runs/$id"
  }
  if ($CommandArgs[0] -eq 'run' -and $CommandArgs[1] -eq 'list') {
    if ($CommandArgs[[array]::IndexOf($CommandArgs, '--workflow') + 1] -ne 'release_qa.yml') {
      throw 'Manual dispatches must never be selected from a list of same-SHA runs'
    }
    $run = @{databaseId = 43; headSha = 'verified-source'; event = 'workflow_run'
      displayTitle = 'Release QA verified-source build 42'}
    if ($failureMode -eq 'resume') { $run.event = 'workflow_dispatch' }
    $decoy = @{databaseId = 99; headSha = 'verified-source'; event = 'workflow_run'
      displayTitle = 'Release QA verified-source build 41'}
    if ($failureMode -eq 'missing') { return ($decoy | ConvertTo-Json -Compress) }
    return (@($decoy, $run) | ConvertTo-Json -Compress)
  }
  if ($CommandArgs[0] -eq 'run' -and $CommandArgs[1] -eq 'watch') {
    if ($CommandArgs[2] -eq $failureMode) { $global:LASTEXITCODE = 1 }
    return
  }
  throw 'Unexpected gh command'
}

$publisher = Join-Path (Split-Path $PSScriptRoot -Parent) 'publish_oculum_github.ps1'
foreach ($mode in @('fresh','resume')) {
  $global:oculumPublishTestCommands.Clear()
  $global:oculumPublishTestFail = $mode
  if ($mode -eq 'resume') { & $publisher -SourceRunId 42 } else { & $publisher }
  $ordered = ($global:oculumPublishTestCommands | Where-Object { $_ -match '^(run watch|python |workflow run)' }) -join '|'
  $expected = 'run watch 43 *--exit-status|python -B scripts/oculum_release_gate.py publication *--source-run-id 42 --sha verified-source --require-latest|workflow run public_downloads.yml * -f run_id=42|run watch 44 *--exit-status|workflow run play_web.yml * -f source_run_id=42|run watch 45 *--exit-status'
  if ($mode -eq 'fresh') { $expected = 'workflow run build_distribution.yml *|run watch 42 *--exit-status|' + $expected }
  if ($ordered -notlike $expected) { throw "Wrong order or identity for $mode workflow checks: $ordered" }
}
$cases = @(
  @{name='42'; error='Workflow fallito: */42.*'; count=1}
  @{name='43'; error='Workflow fallito: */43.*'; count=1}
  @{name='missing'; error='Run release_qa.yml non individuata per la build 42.'; count=1}
  @{name='gate'; error='Gate di pubblicazione fallito.*-SourceRunId 42.'; count=1}
  @{name='gate'; error='Gate di pubblicazione fallito.*-SourceRunId 42.'; count=0; resume=$true}
  @{name='44'; error='Workflow fallito: */44.*'; count=2}
  @{name='45'; error='Workflow fallito: */45.*'; count=3}
  @{name='wrong-title'; error='Origine o commit*play_web.yml.'; count=3}
)
foreach ($mode in @('no-url','ambiguous','foreign-url')) {
  $cases += @{name=$mode; error='GitHub CLI non ha restituito una run univoca*'; count=1}
}
foreach ($mode in @('old-cli','unknown-cli','prerelease-cli','version-error')) {
  foreach ($resume in @($false, $true)) {
    $cases += @{name=$mode; error='Serve GitHub CLI 2.87.0*'; count=0; resume=$resume; preflight=$true}
  }
}
foreach ($mode in @('old','wrong-workflow','untrusted','failed','incomplete')) {
  $expected = if ($mode -in @('failed','incomplete')) { 'La build 42 non risulta completata*' } else { 'Origine o commit*build_distribution.yml.' }
  $cases += @{name=$mode; error=$expected; count=0; resume=$true}
}
foreach ($case in $cases) {
  $global:oculumPublishTestCommands.Clear()
  $global:oculumPublishTestFail = $case.name
  $global:oculumPublishTestSleeps = 0
  $message = ''
  try {
    if ($case.resume) { & $publisher -SourceRunId 42 } else { & $publisher }
  } catch { $message = $_.Exception.Message }
  if ($case.preflight -and ($global:oculumPublishTestCommands -join '|') -ne '--version') {
    throw "Unsupported CLI reached remote commands for $($case.name): $($global:oculumPublishTestCommands -join '|')"
  }
  if ($message -notlike $case.error) { throw "Wrong failure for $($case.name): $message" }
  if ($case.name -eq 'missing' -and ($global:oculumPublishTestSleeps -ne 59 -or
      @($global:oculumPublishTestCommands | Where-Object { $_ -like 'run list *' }).Count -ne 60)) {
    throw 'Missing QA must exhaust exactly 60 bounded polls'
  }
  if (@($global:oculumPublishTestCommands | Where-Object { $_ -like 'workflow run *' }).Count -ne $case.count) {
    throw "Failure $($case.name) must prevent subsequent publication"
  }
}
Write-Host "PASS: fresh build, resume and $($cases.Count) failures. No real GitHub commands executed."
$global:LASTEXITCODE = 0
exit 0
