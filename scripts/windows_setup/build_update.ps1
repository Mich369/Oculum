# Build only the small normal-edition downloader. The offline installer and
# runtime ZIP are separate files and neither is needed by this compiler.
param([Parameter(Mandatory)][string]$PcDirectory)
$ErrorActionPreference = 'Stop'
$root = (Get-Item -LiteralPath "$PSScriptRoot\..\..").FullName
$destination = Join-Path (Get-Item -LiteralPath $PcDirectory).FullName 'Oculum-Aggiorna.exe'
if (Test-Path -LiteralPath $destination) { throw 'Usa una nuova cartella per la candidata.' }
$scratch = New-Item -ItemType Directory -Path (Join-Path $root "build\update-compiler\$([guid]::NewGuid().ToString('N'))")
$compiler = Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$icon = Join-Path $root 'windows\runner\resources\app_icon.ico'
$output = Join-Path $scratch.FullName 'Oculum-Aggiorna.exe'
& $compiler /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 /warnaserror+ "/out:$output" "/win32icon:$icon" `
    /reference:System.IO.Compression.dll /reference:System.Web.Extensions.dll /reference:System.Drawing.dll /reference:System.Windows.Forms.dll `
    "$PSScriptRoot\UpdateCatalog.cs" "$PSScriptRoot\UpdateFiles.cs" "$PSScriptRoot\UpdateWindow.cs" "$PSScriptRoot\InstallSupport.cs"
if ($LASTEXITCODE -ne 0) { throw 'Compilazione aggiornatore Windows non riuscita.' }
$length = (Get-Item -LiteralPath $output).Length
if ($length -le 0 -or $length -gt 1MB) { throw 'Dimensione aggiornatore non valida.' }
[IO.File]::Copy($output, $destination, $false)
Write-Host "Oculum-Aggiorna.exe  $length B  SHA-256 $((Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash)"
