param([ValidateSet('PreFit', 'Current', 'HeadFix', 'SideHair', 'FluffyHair', 'VolumePhysics', 'Preset3704')][string]$Version = 'Current')
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path "$PSScriptRoot/..").Path
$checkpointPath = Join-Path $projectPath '.rollback/custom_student_pre_var_20261215'
$name = switch ($Version) { 'PreFit' { 'pre_fit' } 'HeadFix' { 'head_fix' } 'SideHair' { 'side_hair' } 'FluffyHair' { 'fluffy_hair' } 'VolumePhysics' { 'volume_physics' } 'Preset3704' { 'preset_3704' } 'Current' { 'current' } }
$zipPath = Join-Path $checkpointPath "$name.zip"
$manifestPath = Join-Path $checkpointPath "$name.json"
if ((Test-Path -LiteralPath $zipPath) -or (Test-Path -LiteralPath $manifestPath)) { throw 'Checkpoint already exists; preserve it and review manually.' }
$files = @(Get-ChildItem -LiteralPath (Join-Path $projectPath 'assets/characters/custom_student') -File -Recurse | Where-Object { $_.Extension -ne '.blend1' })
foreach ($extra in @('tools/build_custom_student.py', 'tools/custom_student_rig.py', 'tools/vam_heroine_assets.py', 'tools/prepare_rigged_heroine.gd', 'tools/bake_custom_heroine.gd', 'tools/student_material_builder.gd', 'tests/rigged_heroine_tests.gd', 'tests/dialogue_presentation_tests.gd', 'assets/dialogue/custom_student_preview.tres', 'scenes/characters/custom_student.tscn', 'src/character/custom_student_preview.gd')) {
    $files += Get-Item -LiteralPath (Join-Path $projectPath $extra)
}
if ($Version -in @('HeadFix', 'SideHair', 'FluffyHair', 'VolumePhysics', 'Preset3704')) {
    $files += Get-Item -LiteralPath (Join-Path $projectPath 'tests/student_head_render_tests.gd')
    $files += Get-Item -LiteralPath (Join-Path $projectPath 'tools/inspect_student_head.py')
}
if ($Version -eq 'FluffyHair') {
    $files += Get-Item -LiteralPath (Join-Path $projectPath 'tools/student_loose_hair.py')
}
if ($Version -in @('VolumePhysics', 'Preset3704')) {
    foreach ($extra in @('tools/student_volume_hair.py','src/character/spring_hair.gd','src/character/hair_chain_simulator.gd','src/character/hair_spring_profile.gd','tests/hair_physics_tests.gd','tests/hair_motion_tests.gd')) {
        $files += Get-Item -LiteralPath (Join-Path $projectPath $extra)
    }
}
if ($Version -eq 'Preset3704') {
    $files += Get-Item -LiteralPath (Join-Path $projectPath 'tools/apply_student_preset.py')
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Create)
$records = @()
try {
    foreach ($file in $files) {
        $relative = [IO.Path]::GetRelativePath($projectPath, $file.FullName).Replace('\', '/')
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $relative, [IO.Compression.CompressionLevel]::Fastest) | Out-Null
        $records += [ordered]@{ path = $relative; bytes = $file.Length; sha256 = (Get-FileHash -LiteralPath $file.FullName).Hash }
    }
} finally { $zip.Dispose() }
@{ description = "Independent character $Version checkpoint"; files = $records } | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $manifestPath -Encoding utf8
Write-Output "CHECKPOINT_CREATED $Version files=$($records.Count)"
