# No executable Git or GitHub commands. Exercise the entry point with fakes.
$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$source = 'b' * 40
$errors = @()
foreach ($scriptName in @('build_local_app_candidate', 'smoke_local_app_candidate')) {
  $tokens = $null
  $parseErrors = $null
  $ast = [Management.Automation.Language.Parser]::ParseFile(
    (Join-Path $root "scripts/$scriptName.ps1"), [ref]$tokens, [ref]$parseErrors)
  $normal = $ast.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq 'NormalOnly' }
  if ($parseErrors -or $normal.DefaultValue.Extent.Text -ne '$true') {
    $errors += "$scriptName must default to the normal Windows edition"
  }
}

function git {
  $global:LASTEXITCODE = 0
  switch ($args[0]) {
    'status' { return }
    'branch' { if ($case -eq 'working') { return 'codex/oculum' }; return 'main' }
    'rev-parse' { return $source }
    'remote' {
      if ($case -eq 'other') { return 'https://github.com/Mich369/Oculum-Example.git' }
      return 'git@github.com:Mich369/Oculum.git'
    }
    'push' { $calls.Add('push'); return }
    default { throw 'Unexpected git command' }
  }
}
function Get-Content {
  if (($args -join ' ') -notlike '*STATO-RINASCITA.json*') {
    throw 'Unexpected file'
  }
  return (@{schemaVersion=1; scope='oculum-normal'; releaseHold=($case -eq 'hold')} | ConvertTo-Json)
}
function gh {
  $global:LASTEXITCODE = 0
  if ($args[0] -eq 'run' -and $args[1] -eq 'list' -and $args -contains 'push') {
    $calls.Add('list')
    return (@(
      @{headSha=$source; databaseId=40; headBranch='main'; event='push'}
      @{headSha=$source; databaseId=42; headBranch='main'; event='push'}
      @{headSha=('c' * 40); databaseId=43; headBranch='main'; event='push'}
    ) | ConvertTo-Json)
  }
  if ($args[0] -eq 'run' -and $args[1] -eq 'watch') {
    $calls.Add("watch $($args[2])")
    if ($case -eq 'cancelled') { $global:LASTEXITCODE = 1 }
    return
  }
  if ($args[0] -eq 'api') {
    $calls.Add('catalog')
    $names = @('Oculum-macOS','Oculum-Windows','Oculum-Windows-Folder','Oculum-Linux','Oculum-Android',
      'Oculum-Android-AAB','Oculum-iOS-unsigned','Oculum-Web','Oculum-UI-Catture','Oculum-Verifica-Mostri')
    if ($case -eq 'partial') { $names = $names | Where-Object { $_ -ne 'Oculum-Windows-Folder' } }
    $base = 'https://github.com/Mich369/Oculum/releases/download/oculum-build-42'
    $items = @(foreach ($name in $names) {
      @{name=$name; bytes=250; sha256=('sha256:' + 'd' * 64); url="$base/$name.zip"}
    })
    if ($case -eq 'wrong-run') { $items[0].url = $items[0].url.Replace('build-42','build-41') }
    $catalog = @{one=@{runId=42; workflow='Build distribution'; commit=$source; artifacts=$items}}
    $body = '<!-- OCULUM_DOWNLOADS:' + ($catalog | ConvertTo-Json -Depth 6 -Compress) + ' -->'
    return (@{draft=$false; prerelease=$false; body=$body} | ConvertTo-Json)
  }
  throw 'Unexpected GitHub command'
}
function Start-Sleep { throw 'Unexpected sleep' }

foreach ($case in @('working', 'other', 'hold', 'cancelled', 'wrong-run', 'partial', 'complete')) {
  $calls = [Collections.Generic.List[string]]::new()
  $failed = $false
  try { & (Join-Path $root 'scripts/build_and_publish_github.ps1') }
  catch { $failed = $true }
  $expected = switch ($case) {
    'cancelled' { 'push,list,watch 42' }
    { $_ -in @('wrong-run','partial','complete') } { 'push,list,watch 42,catalog' }
    default { '' }
  }
  if ($failed -ne ($case -ne 'complete') -or ($calls -join ',') -ne $expected) {
    $errors += "Unexpected actions for $case [$($calls -join ',')]"
  }
}
if ($errors) { throw ($errors -join ' / ') }
Write-Host 'Local edition defaults, branch, remote, hold, failed build and catalog verified offline.'
