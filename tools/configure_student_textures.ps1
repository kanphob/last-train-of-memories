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
    $content = [regex]::Replace($content, '(?m)^process/size_limit=\d+', 'process/size_limit=2048')
    $content = $content.Replace('mipmaps/generate=false', 'mipmaps/generate=true')
    $content = [regex]::Replace($content, '(?m)^compress/mode=\d+', 'compress/mode=2')
    if ($file.Name -match 'normal') { $content = $content.Replace('compress/normal_map=0', 'compress/normal_map=1') }
    [IO.File]::WriteAllText($file.FullName, $content, [Text.UTF8Encoding]::new($false))
    $count++
}
Write-Output "Configured $count textures in ${TargetDir}: 2K, mipmaps, VRAM compression, linear normal maps. Reimport Godot next."
