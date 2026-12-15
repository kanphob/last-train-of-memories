param([ValidateSet('RestoreBase', 'EnableCosmetics')][string]$Mode = 'RestoreBase')
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path "$PSScriptRoot/..").Path
$backupPath = Join-Path $projectPath 'assets/characters/scene03_custom/rollback/pre_rig'
$shaderPath = Join-Path $projectPath 'assets/shaders/soft_toon.gdshader'
$originalPath = Join-Path $backupPath 'soft_toon.gdshader.snapshot'
$cosmeticsPath = Join-Path $backupPath 'soft_toon_with_makeup.gdshader.snapshot'
$currentHash = (Get-FileHash -LiteralPath $shaderPath).Hash
$knownHashes = @((Get-FileHash -LiteralPath $originalPath).Hash, (Get-FileHash -LiteralPath $cosmeticsPath).Hash)
if ($currentHash -notin $knownHashes) {
    throw 'The shared shader has newer edits. Nothing was overwritten; compare the snapshots manually.'
}
$sourcePath = if ($Mode -eq 'RestoreBase') { $originalPath } else { $cosmeticsPath }
[IO.File]::WriteAllBytes($shaderPath, [IO.File]::ReadAllBytes($sourcePath))
Write-Output "Custom student rollback: $Mode. Restart Godot to apply."
Write-Output 'Scene 03, original characters and animations are untouched. The independent character files are retained.'
