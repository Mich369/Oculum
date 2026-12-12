# Run only when ready to build and publish the source already pushed to GitHub.
param(
  [string]$Repository = 'Mich369/Oculum',
  [string]$Branch = 'main'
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
function Wait-VerifiedWorkflow([string]$Workflow, [DateTimeOffset]$Since, [string]$Event, [string]$Title) {
  $run = $null
  for ($attempt = 0; $attempt -lt 60; $attempt++) {
    $runs = @(Invoke-GitHubJson -Arguments @('run','list','--repo',$Repository,'--workflow',$Workflow,
      '--branch',$Branch,'--event',$Event,'--commit',$script:sourceCommit,'--limit','20',
      '--json','databaseId,headSha,createdAt,url,displayTitle'))
    $run = $runs | Where-Object {
      $_.headSha -eq $script:sourceCommit -and [DateTimeOffset]$_.createdAt -ge $Since -and
        (!$Title -or $_.displayTitle -ceq $Title)
    } | Sort-Object createdAt -Descending | Select-Object -First 1
    if ($run) { break }
    Start-Sleep -Seconds 5
  }
  if (!$run) { throw "Run $Workflow non individuata: controlla GitHub Actions prima di riprovare." }
  Write-Host $run.url
  & gh run watch $run.databaseId --repo $Repository --exit-status | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "Workflow fallito: $($run.url). Nessuna pubblicazione successiva avviata." }
  return $run
}
function Start-VerifiedWorkflow([string]$Workflow, [string[]]$Fields = @(), [string]$Title = '') {
  $since = [DateTimeOffset]::UtcNow.AddSeconds(-5)
  & gh workflow run $Workflow --repo $Repository --ref $Branch @Fields | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "Impossibile avviare $Workflow" }
  return Wait-VerifiedWorkflow -Workflow $Workflow -Since $since -Event 'workflow_dispatch' -Title $Title
}
if ($Repository -cne 'Mich369/Oculum' -or $Branch -cne 'main') {
  throw 'La pubblicazione richiede il ramo main di Mich369/Oculum.'
}
& gh auth status --hostname github.com
if ($LASTEXITCODE -ne 0) { throw 'Autenticati con gh auth login e riprova.' }
$branchInfo = Invoke-GitHubJson -Arguments @('api',"repos/$Repository/commits/$Branch")
$script:sourceCommit = $branchInfo.sha
Write-Host "Build del commit remoto $script:sourceCommit ($Branch). I file locali non pubblicati non sono inclusi."
$distribution = Start-VerifiedWorkflow 'build_distribution.yml'
$sourceId = $distribution.databaseId
# The build triggers QA asynchronously. Never reuse another build of this SHA.
$null = Wait-VerifiedWorkflow -Workflow 'release_qa.yml' -Since $distribution.createdAt -Event 'workflow_run' `
  -Title "Release QA $script:sourceCommit build $sourceId"
# Check the hold and signed evidence before dispatch as well as inside each publisher.
& python -B scripts/oculum_release_gate.py publication --repository $Repository --source-run-id $sourceId --sha $script:sourceCommit --require-latest
if ($LASTEXITCODE -ne 0) { throw 'Gate di pubblicazione fallito. Nessun avvio manuale di download o Pages.' }
$null = Start-VerifiedWorkflow -Workflow 'public_downloads.yml' -Fields @('-f',"run_id=$sourceId") `
  -Title "Publish public downloads build $sourceId"
$null = Start-VerifiedWorkflow -Workflow 'play_web.yml' -Fields @('-f',"source_run_id=$sourceId") `
  -Title "Play Oculum build $sourceId"
Write-Host 'Build, download pubblici e pagina web completati su GitHub.'
Write-Host "https://github.com/$Repository/releases/tag/oculum-downloads"
