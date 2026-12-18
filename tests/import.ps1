param([Parameter(Mandatory)][string]$Godot,[Parameter(Mandatory)][string]$Project)
$ErrorActionPreference='Stop'
$dest = Join-Path ([IO.Path]::GetTempPath()) ("anchor-import-"+[guid]::NewGuid())
New-Item -ItemType Directory $dest | Out-Null
Copy-Item -Recurse "$PSScriptRoot/../addons" $dest
Copy-Item "$PSScriptRoot/import.gd" $dest

Set-Content -Encoding utf8NoBOM -LiteralPath "$dest/project.godot" -Value @(
'config_version=5'
'[application]'
'config/name="Anchor Import Test"'
 '[rendering]'
'renderer/rendering_method="gl_compatibility"'
)
# Register the native classes before enabling the editor importer, as in a new project.
function Invoke-AnchorImport {
    # Give the editor time to finish registering extension classes on fresh runners.
    $log=& $Godot --headless --path $dest --editor --max-fps 60 --quit-after 180 --verbose 2>&1
    $code=$LASTEXITCODE
    if ($code -or ($log -match 'ERROR:|handle_crash')) {
        $log
        throw "Godot import failed (exit $code)"
    }
}
Invoke-AnchorImport
Copy-Item $Project "$dest/chest.anchor"
Add-Content -LiteralPath "$dest/project.godot" -Value @(
'[editor_plugins]'
'enabled=PackedStringArray("res://addons/anchor_import/plugin.cfg")'
)
foreach($pass in 1,2){
    if ($pass -eq 2) {
        Start-Sleep -Seconds 2
        Add-Content -LiteralPath "$dest/chest.anchor" -Value ' '
    }
    Invoke-AnchorImport
    $run=& $Godot --headless --path $dest --quit-after 120 --script res://import.gd 2>&1
    $run
    if($LASTEXITCODE -or ($run -match 'ERROR:') -or !($run -match '^PASS imported')){throw 'playback failed'}
}
Write-Output "Evidence $dest"
