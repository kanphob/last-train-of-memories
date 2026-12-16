param(
    [string]$TargetDir = 'assets/characters/custom_student'
)
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path "$PSScriptRoot/..").Path
$assetPath = Join-Path $projectPath $TargetDir
$count = 0
foreach ($file in Get-ChildItem -LiteralPath $assetPath -Recurse -File | Where-Object Name -match '\.(png|jpg)\.import$') {
    # Dialogue sprites retain their independent lossless 2D import settings.
    if ($file.FullName.StartsWith((Join-Path $assetPath 'portraits') + '\', [StringComparison]::OrdinalIgnoreCase)) { continue }
    $content = [IO.File]::ReadAllText($file.FullName)
    $facePriority = $file.Name -match '^face_(base|makeup)\.png\.import$'
    $sizeLimit = if ($facePriority) { 4096 } else { 2048 }
    $content = [regex]::Replace($content, '(?m)^process/size_limit=\d+', "process/size_limit=$sizeLimit")
    $content = $content.Replace('mipmaps/generate=false', 'mipmaps/generate=true')
    $compression = if ($facePriority) { 0 } else { 2 }
    $content = [regex]::Replace($content, '(?m)^compress/mode=\d+', "compress/mode=$compression")
    if ($file.Name -match 'normal') { $content = $content.Replace('compress/normal_map=0', 'compress/normal_map=1') }
    [IO.File]::WriteAllText($file.FullName, $content, [Text.UTF8Encoding]::new($false))
    $count++
}
Write-Output "Configured $count textures in ${TargetDir}: lossless 4K face base/makeup; other maps 2K VRAM compressed with mipmaps. Reimport Godot next."
