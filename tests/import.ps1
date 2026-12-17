param([Parameter(Mandatory)][string]$Godot,[Parameter(Mandatory)][string]$Project)
$ErrorActionPreference='Stop'
$dest = Join-Path ([IO.Path]::GetTempPath()) ("anchor-import-"+[guid]::NewGuid())
New-Item -ItemType Directory $dest | Out-Null
Copy-Item -Recurse "$PSScriptRoot/../addons" $dest
Copy-Item "$PSScriptRoot/import.gd" $dest
Copy-Item $Project "$dest/chest.anchor"
Set-Content -Encoding utf8NoBOM -LiteralPath "$dest/project.godot" -Value @(
'config_version=5'
'[application]'
'config/name="Anchor Import Test"'
'[editor_plugins]'
'enabled=PackedStringArray("res://addons/anchor_import/plugin.cfg")'
)
foreach($pass in 1,2){
    if ($pass -eq 2) {
        Start-Sleep -Seconds 2
        Add-Content -LiteralPath "$dest/chest.anchor" -Value ' '
    }
    $log=& $Godot --headless --path $dest --import 2>&1
    if($LASTEXITCODE -or ($log -match 'ERROR:')){$log;throw 'import failed'}
    $run=& $Godot --headless --path $dest --quit-after 120 --script res://import.gd 2>&1
    $run
    if($LASTEXITCODE -or ($run -match 'ERROR:') -or !($run -match '^PASS imported')){throw 'playback failed'}
}
Write-Output "Evidence $dest"
