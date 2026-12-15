param([switch]$VerifyOnly)
$ErrorActionPreference = 'Stop'
$projectPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$backupRoot = Join-Path $projectPath '.rollback/fringe_fit_20261216'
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
Write-Output "Student fit rollback $(if ($VerifyOnly) {'verified'} else {'restored'}): $($before.Count) files. New helper/profile files remain unreferenced. Reimport/restart Godot."
