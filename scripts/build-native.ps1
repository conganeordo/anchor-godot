param([string]$Project)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$target = Join-Path $root 'native/target'
$name = if ($IsLinux) { 'libanchor_godot.so' } elseif ($IsMacOS) { 'libanchor_godot.dylib' } else { 'anchor_godot.dll' }
& cargo build --locked --release --manifest-path "$root/native/Cargo.toml" --target-dir $target
if ($LASTEXITCODE) { throw 'AnchorCore build failed. Check the sibling anchor-rust checkout.' }
$paths = @($root)
if ($Project) {
    if (!(Test-Path -LiteralPath "$Project/addons/anchor/anchor.gdextension")) { throw 'Install the Anchor addon first.' }
    $paths += $Project
}
foreach ($path in $paths) {
    $dest = Join-Path $path "addons/anchor/bin/$name"
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
    $lib = Join-Path $target "release/$name"
    if ((Test-Path -LiteralPath $dest) -and (Get-FileHash $lib).Hash -eq (Get-FileHash $dest).Hash) { continue }
    Copy-Item -LiteralPath $lib -Destination $dest -Force
}
