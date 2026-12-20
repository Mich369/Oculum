# Synthetic ZIPs only. Load the compiled installation logic without starting the GUI.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
$root = (Get-Item -LiteralPath "$PSScriptRoot\..\..").FullName
$suite = New-Item -ItemType Directory -Path "$root\build\setup-tests\$([guid]::NewGuid().ToString('N'))"
$required = @('oculum.exe','flutter_windows.dll','data/app.so','data/icudtl.dat','WebView2Loader.dll','vcruntime140.dll','msvcp140.dll','data/flutter_assets/test.txt')

function New-Sample([string]$name, [string[]]$paths) {
    $pc = New-Item -ItemType Directory -Path "$suite\$name\pc"
    $archive = Join-Path $pc.FullName 'Oculum-Windows.zip'
    $file = [IO.File]::Open($archive, [IO.FileMode]::CreateNew)
    $zip = [IO.Compression.ZipArchive]::new($file, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($path in $paths) {
            $writer = [IO.StreamWriter]::new($zip.CreateEntry($path).Open())
            try { $writer.Write($path) } finally { $writer.Dispose() }
        }
    } finally { $zip.Dispose(); $file.Dispose() }
    & "$PSScriptRoot\build.ps1" -PcDirectory $pc.FullName
    if (!(Test-Path -LiteralPath "$pc\Oculum-Aggiorna.exe" -PathType Leaf)) { throw "Missing incremental Windows installer" }
    $install = [Reflection.Assembly]::LoadFile("$pc\Oculum-Setup.exe").GetType('OculumPackage').GetMethod('Install')
    return @{ method=$install; archive=$archive; folder="$suite\$name\install" }
}

function Invoke-Sample($sample, [string]$expected) {
    $script:lastValue = 0
    $notify = [Action[int]]{param($value) if ($value -lt $script:lastValue) { throw 'Progress reversed' }; $script:lastValue = $value}
    try {
        $exe = $sample.method.Invoke($null, @($sample.archive.psobject.BaseObject,$sample.folder.psobject.BaseObject,$notify.psobject.BaseObject))
    } catch {
        if (!$expected -or !$_.Exception.GetBaseException().Message.Contains($expected)) { throw }
        Write-Host "PASS $expected"
        return
    }
    if ($expected -or $script:lastValue -ne 100) { throw "Unexpected success, expected $expected" }
    foreach ($path in $required) {
        if ([IO.File]::ReadAllText((Join-Path (Split-Path $exe) $path)) -cne $path) { throw 'Corrupt file' }
    }
    Write-Host 'PASS extraction and progress'
}

$valid = New-Sample 'valid' $required
New-Item -ItemType Directory -Path "$($valid.folder)\previous" | Out-Null
[IO.File]::WriteAllText("$($valid.folder)\previous\save.json",'unchanged')
Invoke-Sample $valid ''
Invoke-Sample $valid 'presente'
if ([IO.File]::ReadAllText("$($valid.folder)\previous\save.json") -ne 'unchanged') { throw 'Modified previous save' }
$valid.folder = "$suite\invalid"
Add-Content -LiteralPath $valid.archive -Value 'changed'
Invoke-Sample $valid 'ZIP incompleto'
$valid.archive = "$suite\missing.zip"
Invoke-Sample $valid 'Metti Oculum'
Invoke-Sample (New-Sample 'escape' ($required + '../outside')) 'Percorso non valido'
Invoke-Sample (New-Sample 'stream' ($required + 'data/a:b')) 'Percorso non valido'
Invoke-Sample (New-Sample 'duplicate' ($required + 'OCULUM.EXE')) 'duplicato'
Invoke-Sample (New-Sample 'missing' @('oculum.exe')) 'mancante'
if ((Test-Path "$suite\escape\install") -or (Test-Path "$suite\invalid")) { throw 'Wrote unverified files' }
Write-Host "PASS isolated in $suite"
& "$PSScriptRoot\test_update.ps1"
& "$PSScriptRoot\test_bridge.ps1"
