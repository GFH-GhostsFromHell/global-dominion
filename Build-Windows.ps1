param([string]$GodotExe = "", [ValidateSet("Windows","Android","Both")][string]$Target = "Windows")
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$Project = $PSScriptRoot
$Version = '4.4.1'
$Release = "$Version-stable"
$Base = "https://github.com/godotengine/godot-builds/releases/download/$Release"
$Cache = Join-Path $env:LOCALAPPDATA 'GlobalDominionBuildTools'
$Tools = Join-Path $Cache $Release
$Templates = Join-Path $env:APPDATA "Godot\export_templates\$Version.stable"
$Dist = Join-Path $Project 'dist'
$Output = Join-Path $Dist 'GlobalDominion.exe'
New-Item -ItemType Directory -Force $Tools,$Dist | Out-Null
function Download-Official([string]$Url,[string]$Path) {
    if (!(Test-Path -LiteralPath $Path)) {
        Write-Host "Downloading $Url"
        $Partial = "$Path.partial"
        try {
            Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $Partial
            Move-Item -Force -LiteralPath $Partial -Destination $Path
        } finally {
            if (Test-Path -LiteralPath $Partial) { Remove-Item -LiteralPath $Partial -Force }
        }
    }
}
if ([string]::IsNullOrWhiteSpace($GodotExe)) {
    $EditorZip = Join-Path $Tools "Godot_v$Release`_win64.exe.zip"
    $EditorDir = Join-Path $Tools 'editor'
    $GodotExe = Join-Path $EditorDir "Godot_v$Release`_win64_console.exe"
    if (!(Test-Path -LiteralPath $GodotExe)) {
        Download-Official "$Base/Godot_v$Release`_win64.exe.zip" $EditorZip
        Expand-Archive -LiteralPath $EditorZip -DestinationPath $EditorDir -Force
    }
}
if (!(Test-Path -LiteralPath $GodotExe)) { throw "Godot console executable not found: $GodotExe" }
$Reported = (& $GodotExe --version | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $Reported -notmatch '^4\.4\.1\.stable') { throw "Expected Godot 4.4.1 stable; received $Reported" }
$RequiredTemplates = @()
if ($Target -in @('Windows','Both')) { $RequiredTemplates += 'windows_release_x86_64.exe' }
if ($Target -in @('Android','Both')) { $RequiredTemplates += @('android_release.apk','android_debug.apk') }
foreach ($TemplateName in $RequiredTemplates) {
$Template = Join-Path $Templates $TemplateName
if (!(Test-Path -LiteralPath $Template)) {
    $Archive = Join-Path $Tools "Godot_v$Release`_export_templates.tpz"
    Download-Official "$Base/Godot_v$Release`_export_templates.tpz" $Archive
    # Extract only the Windows release template, avoiding installation of other platforms.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $Zip = [System.IO.Compression.ZipFile]::OpenRead($Archive)
    try {
        $Entry = $Zip.Entries | Where-Object { $_.FullName -eq "templates/$TemplateName" } | Select-Object -First 1
        if ($null -eq $Entry) { throw "Required export template not found: $TemplateName" }
        New-Item -ItemType Directory -Force $Templates | Out-Null
        [System.IO.Compression.ZipFileExtensions]::ExtractToFile($Entry,$Template,$true)
    } finally { $Zip.Dispose() }
}
}
Write-Host 'Importing project assets and checking scripts...'
$ImportLog = Join-Path $Dist 'import.log'
& $GodotExe --headless --path $Project --editor --import --log-file $ImportLog
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed. See dist/import.log.' }
if ((Test-Path $ImportLog) -and (Select-String -Path $ImportLog -Pattern 'SCRIPT ERROR|Parse Error' -Quiet)) { throw 'Godot reported script errors. See dist/import.log.' }
if ($Target -in @('Windows','Both')) {
Write-Host 'Exporting native Windows executable...'
if (Test-Path -LiteralPath $Output) { Remove-Item -LiteralPath $Output -Force }
& $GodotExe --headless --path $Project --export-release 'Windows Desktop' $Output --log-file (Join-Path $Dist 'export.log')
if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $Output)) { throw 'Windows export failed. See dist/export.log.' }
$File = [System.IO.File]::OpenRead($Output)
try { if ($File.ReadByte() -ne 77 -or $File.ReadByte() -ne 90) { throw 'Output does not have a Windows executable header.' } } finally { $File.Dispose() }
Get-FileHash -Algorithm SHA256 -LiteralPath $Output | Format-List
Write-Host "Build created: $Output"
Write-Host 'This unsigned preview still requires a Windows gameplay smoke test.'

}
if ($Target -in @('Android','Both')) {
    foreach ($name in @('GODOT_ANDROID_KEYSTORE_RELEASE_PATH','GODOT_ANDROID_KEYSTORE_RELEASE_USER','GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD')) {
        if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($name))) { throw "Set $name for this build. See BUILD.md." }
    }
    if (!(Test-Path -LiteralPath $env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH)) { throw 'Android signing keystore not found.' }
    $Apk = Join-Path $Dist 'GlobalDominion.apk'
    if (Test-Path -LiteralPath $Apk) { Remove-Item -LiteralPath $Apk -Force }
    & $GodotExe --headless --path $Project --export-release 'Android' $Apk --log-file (Join-Path $Dist 'android-export.log')
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath $Apk)) { throw 'Android export failed. See dist/android-export.log.' }
    Get-FileHash -Algorithm SHA256 -LiteralPath $Apk | Format-List
    Write-Host "APK created: $Apk. Verify signature and test installation before distribution."
}
