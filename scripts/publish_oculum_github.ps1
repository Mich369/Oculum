# Run only when ready to build and publish the source already pushed to GitHub.
param(
  [string]$Repository = 'Mich369/Oculum',
  [string]$Branch = 'main',
  # Resume an existing candidate after collecting the receipt for its exact build.
  [ValidatePattern('^[1-9][0-9]*$')][string]$SourceRunId
)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path $PSScriptRoot -Parent)
if (!(Get-Command gh -ErrorAction SilentlyContinue)) {
  throw 'Installa GitHub CLI: winget install --id GitHub.cli; riapri PowerShell e usa gh auth login.'
}
function Invoke-GitHubJson([string[]]$Arguments) {
  $raw = & gh @Arguments
  if ($LASTEXITCODE -ne 0) { throw ('Comando GitHub fallito: gh ' + ($Arguments -join ' ')) }
  return ($raw | ConvertFrom-Json)
}
function Wait-RunSuccess([string]$RunId) {
  $url = "https://github.com/$Repository/actions/runs/$RunId"
  Write-Host $url
  & gh run watch $RunId --repo $Repository --exit-status | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "Workflow fallito: $url. Nessuna pubblicazione successiva avviata." }
}
function Wait-ReleaseQa([string]$BuildId) {
  $title = "Release QA $script:sourceCommit build $BuildId"
  $run = $null
  for ($attempt = 0; $attempt -lt 60; $attempt++) {
    $runs = @(Invoke-GitHubJson -Arguments @('run','list','--repo',$Repository,'--workflow','release_qa.yml',
      '--branch',$Branch,'--commit',$script:sourceCommit,'--limit','100',
      '--json','databaseId,headSha,event,displayTitle'))
    $run = $runs | Where-Object {
      $_.headSha -ceq $script:sourceCommit -and $_.displayTitle -ceq $title -and
        $_.event -in @('workflow_run','workflow_dispatch') -and $_.databaseId -match '^[1-9][0-9]*$'
    } | Sort-Object databaseId -Descending | Select-Object -First 1
    if ($run) { break }
    if ($attempt -lt 59) { Start-Sleep -Seconds 5 }
  }
  if (!$run) { throw "Run release_qa.yml non individuata per la build $BuildId." }
  Wait-RunSuccess $run.databaseId
}
function Get-VerifiedRun([string]$RunId, [string]$Workflow, [string]$Title, [switch]$Resume) {
  $run = Invoke-GitHubJson -Arguments @('api',"repos/$Repository/actions/runs/$RunId")
  if ("$($run.id)" -cne $RunId -or $run.path -cne ".github/workflows/$Workflow" -or
      $run.head_sha -cne $script:sourceCommit -or $run.head_branch -cne $Branch -or
      $run.head_repository.full_name -cne $Repository -or
      ($Title -and $run.display_title -cne $Title) -or
      ($run.event -cne 'workflow_dispatch' -and !($Resume -and $run.event -ceq 'push'))) {
    throw "Origine o commit della run $RunId non corrispondente a $Workflow."
  }
  if ($Resume -and ($run.status -cne 'completed' -or $run.conclusion -cne 'success')) {
    throw "La build $RunId non risulta completata con successo."
  }
  return $run
}
function Start-VerifiedWorkflow([string]$Workflow, [string[]]$Fields = @(), [string]$Title = '') {
  $response = & gh workflow run $Workflow --repo $Repository --ref $Branch @Fields
  if ($LASTEXITCODE -ne 0) { throw "Impossibile avviare $Workflow" }
  # Same-SHA dispatches share the title. Only the URL returned by this
  # dispatch uniquely identifies our run. Never guess from a time window.
  $pattern = '(?<!\S)' + [regex]::Escape("https://github.com/$Repository/actions/runs/") + '([1-9][0-9]*)/?(?=\s|$)'
  $urls = [regex]::Matches(($response -join "`n"), $pattern)
  if ($urls.Count -ne 1) {
    throw "GitHub CLI non ha restituito una run univoca per $Workflow. Controlla Actions prima di riprovare."
  }
  $runId = $urls[0].Groups[1].Value
  $run = Get-VerifiedRun -RunId $runId -Workflow $Workflow -Title $Title
  Wait-RunSuccess $runId
  return $run
}
if ($Repository -cne 'Mich369/Oculum' -or $Branch -cne 'main') {
  throw 'La pubblicazione richiede il ramo main di Mich369/Oculum.'
}
# Older clients can dispatch successfully without returning the created run
# URL. Reject them before any remote command, also when resuming publication.
$versionOutput = & gh --version
$versionMatch = [regex]::Match(($versionOutput -join "`n"), '^gh version ([0-9]+\.[0-9]+\.[0-9]+)(?=\s|$)')
[version]$cliVersion = $null
if ($LASTEXITCODE -ne 0 -or !$versionMatch.Success -or
    ![version]::TryParse($versionMatch.Groups[1].Value, [ref]$cliVersion) -or
    $cliVersion -lt [version]'2.87.0') {
  throw 'Serve GitHub CLI 2.87.0 o successiva per identificare la run creata. Aggiorna gh e verifica gh --version.'
}
& gh auth status --hostname github.com
if ($LASTEXITCODE -ne 0) { throw 'Autenticati con gh auth login e riprova.' }
$branchInfo = Invoke-GitHubJson -Arguments @('api',"repos/$Repository/commits/$Branch")
$script:sourceCommit = $branchInfo.sha
Write-Host "Build del commit remoto $script:sourceCommit ($Branch). I file locali non pubblicati non sono inclusi."
if ($PSBoundParameters.ContainsKey('SourceRunId')) {
  $distribution = Get-VerifiedRun -RunId $SourceRunId -Workflow 'build_distribution.yml' -Resume
} else {
  $distribution = Start-VerifiedWorkflow 'build_distribution.yml'
}
$sourceId = $distribution.id
# The build triggers QA asynchronously. Never reuse another build of this SHA.
Wait-ReleaseQa $sourceId
# Check the hold and signed evidence before dispatch as well as inside each publisher.
& python -B scripts/oculum_release_gate.py publication --repository $Repository --source-run-id $sourceId --sha $script:sourceCommit --require-latest
if ($LASTEXITCODE -ne 0) { throw "Gate di pubblicazione fallito. Per riprendere la stessa candidata usa -SourceRunId $sourceId." }
$null = Start-VerifiedWorkflow -Workflow 'public_downloads.yml' -Fields @('-f',"run_id=$sourceId") `
  -Title "Publish public downloads build $sourceId"
$null = Start-VerifiedWorkflow -Workflow 'play_web.yml' -Fields @('-f',"source_run_id=$sourceId") `
  -Title "Play Oculum build $sourceId"
Write-Host 'Build, download pubblici e pagina web completati su GitHub.'
Write-Host "https://github.com/$Repository/releases/tag/oculum-downloads"
