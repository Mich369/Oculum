param([Parameter(Mandatory)][string]$PcDirectory)
$ErrorActionPreference = 'Stop'
$directory = (Get-Item -LiteralPath $PcDirectory).FullName
if (Test-Path -LiteralPath (Join-Path $directory 'Oculum-Aggiorna.exe')) { throw 'Aggiornatore esistente, usare una nuova cartella.' }
$archive = Join-Path $directory 'Oculum-Windows.zip'
$target = Join-Path $directory 'Oculum-Setup.exe'
if (Test-Path -LiteralPath $target) { throw "Setup esistente, usare una nuova cartella: $target" }
$hash = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash
$root = (Get-Item -LiteralPath "$PSScriptRoot\..\..").FullName
$scratch = New-Item -ItemType Directory -Path (Join-Path $root "build\setup-compiler\$([guid]::NewGuid().ToString('N'))")
$binding = Join-Path $scratch.FullName 'Package.cs'
"internal static class Package { internal const string Sha256 = `"$hash`"; }" |
    Set-Content -LiteralPath $binding -Encoding ascii
$compiler = Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$icon = Join-Path $root 'windows\runner\resources\app_icon.ico'
$output = Join-Path $scratch.FullName 'Oculum-Setup.exe'
& $compiler /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 /warnaserror+ "/out:$output" "/win32icon:$icon" `
    /reference:System.IO.Compression.dll /reference:System.Drawing.dll /reference:System.Windows.Forms.dll `
    "$PSScriptRoot\Setup.cs" "$PSScriptRoot\InstallSupport.cs" $binding
if ($LASTEXITCODE -ne 0) { throw 'Compilazione del programma di installazione non riuscita.' }
[IO.File]::Copy($output, $target, $false)
Write-Host "Oculum-Setup.exe  $((Get-Item -LiteralPath $target).Length) B  ZIP SHA-256 $hash"
& "$PSScriptRoot\build_update.ps1" -PcDirectory $directory
