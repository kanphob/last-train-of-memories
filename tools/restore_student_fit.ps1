param([switch]$VerifyOnly, [ValidateSet('BeforeFit','DialogueCleanup','HeroineFall')][string]$Version = 'BeforeFit')
$ErrorActionPreference = 'Stop'
$projectPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$checkpoints = @{BeforeFit='.rollback/fringe_fit_20261216'; DialogueCleanup='.rollback/student_dialogue_cleanup_20261216'; HeroineFall='.rollback/heroine_fall_20261216'}
$backupRoot = Join-Path $projectPath $checkpoints[$Version]
$before = @(Get-Content -LiteralPath (Join-Path $backupRoot 'manifest.json') -Raw | ConvertFrom-Json)
$after = @(Get-Content -LiteralPath (Join-Path $backupRoot 'after.json') -Raw | ConvertFrom-Json)
$allowed = @(
    'tools/student_volume_hair.py', 'tools/build_custom_student.py', 'tools/student_material_builder.gd',
    'assets/characters/custom_student/heroine_skinned.glb',
    'assets/characters/custom_student/dcc/heroine_editable.blend',
    'assets/characters/custom_student/build_report.json',
    'assets/characters/custom_student/heroine_runtime.tscn',
    'assets/characters/custom_student/heroine_definition.tres',
    'assets/characters/custom_student/material_profile.json'
)
if ($Version -eq 'DialogueCleanup') {
    $allowed = @(
        'tools/student_wardrobe_fit.py', 'tools/student_face_shapes.py', 'tools/build_custom_student.py',
        'tools/verify_student_faces.py', 'src/dialogue/dialogue_view.gd', 'src/character/character_face.gd',
        'assets/characters/custom_student/appearance_profile.json',
        'assets/characters/custom_student/heroine_skinned.glb',
        'assets/characters/custom_student/heroine_runtime.tscn',
        'assets/characters/custom_student/dcc/heroine_editable.blend',
        'assets/characters/custom_student/build_report.json',
        'assets/characters/custom_student/material_profile.json',
        'src/story/scene03_sequence.gd', 'scenes/story/phoenix_pearl.tscn',
        'assets/characters/male_student.tres', 'assets/characters/female_student.tres',
        'assets/characters/custom_student/heroine_definition.tres',
        'assets/animations/male_walks.res', 'assets/animations/female_walks.res',
        'assets/characters/custom_student/heroine_animations.res', 'src/story/scene03_pacing.gd',
        'src/dialogue/dialogue_conversation.gd', 'assets/dialogue/scene03_accident.tres'
    )
}
if ($Version -eq 'HeroineFall') {
    $allowed = @(
        'tools/bake_scene03_recovery.gd', 'src/story/scene03_sequence.gd', 'src/story/scene03_pacing.gd',
        'assets/characters/male_student.tres', 'assets/characters/female_student.tres',
        'assets/characters/custom_student/heroine_definition.tres',
        'assets/animations/male_walks.res', 'assets/animations/female_walks.res',
        'assets/characters/custom_student/heroine_animations.res',
        'tools/student_face_shapes.py', 'tools/verify_student_faces.py',
        'src/character/character_definition.gd', 'src/character/character_presentation.gd',
        'src/character/character_face.gd', 'assets/characters/custom_student/heroine_skinned.glb',
        'assets/characters/custom_student/heroine_runtime.tscn',
        'assets/characters/custom_student/dcc/heroine_editable.blend',
        'assets/characters/custom_student/build_report.json', 'assets/characters/custom_student/material_profile.json'
    )
}
if ($before.Count -ne $allowed.Count) { throw 'Unexpected fit backup scope' }
foreach ($record in $before) {
    if ($record.path -cnotin $allowed) { throw "Unexpected path: $($record.path)" }
    $source = [IO.Path]::GetFullPath((Join-Path $backupRoot $record.path))
    $target = [IO.Path]::GetFullPath((Join-Path $projectPath $record.path))
    if (-not $source.StartsWith($backupRoot + '\', [StringComparison]::OrdinalIgnoreCase) -or
        -not $target.StartsWith($projectPath + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe fit rollback path' }
    if ((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $record.sha256) { throw "Backup checksum failed: $($record.path)" }
    $known = @($record.sha256) + @($after | Where-Object { $_.path -ceq $record.path } | ForEach-Object { $_.sha256 })
    if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -notin $known) { throw "Unrecognized newer edit: $($record.path)" }
}
if (-not $VerifyOnly) {
    foreach ($record in $before) {
        Copy-Item -LiteralPath (Join-Path $backupRoot $record.path) -Destination (Join-Path $projectPath $record.path) -Force
    }
}
Write-Output "Student fit rollback $Version $(if ($VerifyOnly) {'verified'} else {'restored'}): $($before.Count) files. New helper/profile files remain unreferenced. Reimport/restart Godot."
