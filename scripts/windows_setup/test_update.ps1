# Offline, synthetic-only checks for the same C# engine as Oculum-Aggiorna.exe.
$ErrorActionPreference = 'Stop'
$root = (Get-Item -LiteralPath "$PSScriptRoot/../..").FullName
$suite = New-Item -ItemType Directory -Path (Join-Path $root "build/update-tests/$([guid]::NewGuid().ToString('N'))")
$test = Join-Path $suite.FullName 'UpdateChecks.exe'
$files = @("$PSScriptRoot/UpdateCatalog.cs", "$PSScriptRoot/UpdateFiles.cs", "$PSScriptRoot/UpdateTests.cs")
Push-Location -LiteralPath $suite.FullName
try {
    if ($env:OS -eq 'Windows_NT') {
        $compiler = Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
        & $compiler /nologo /target:exe /platform:x64 /codepage:65001 /warnaserror+ "/out:$test" `
            /reference:System.IO.Compression.dll /reference:System.Web.Extensions.dll @files
        if ($LASTEXITCODE -ne 0) { throw 'Compilazione prove aggiornatore non riuscita.' }
        & $test
    } else {
        & mcs -langversion:5 -warnaserror "-out:$test" -r:System.Web.Extensions -r:System.IO.Compression @files
        if ($LASTEXITCODE -ne 0) { throw 'Compilazione prove Mono non riuscita.' }
        & mono $test
    }
    if ($LASTEXITCODE -ne 0) { throw 'Prove aggiornatore non superate.' }
} finally { Pop-Location }
