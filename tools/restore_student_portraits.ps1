param([switch]$VerifyOnly)
$ErrorActionPreference = 'Stop'
$projectPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$backupRoot = Join-Path $projectPath '.rollback/portrait_poses_before_20261216'
$before = @(Get-Content -LiteralPath (Join-Path $backupRoot 'manifest.json') -Raw | ConvertFrom-Json)
$after = @(Get-Content -LiteralPath (Join-Path $backupRoot 'after.json') -Raw | ConvertFrom-Json)
$allowed = @(
    'src/dialogue/dialogue_entry.gd', 'src/dialogue/dialogue_conversation.gd', 'src/dialogue/dialogue_view.gd',
    'assets/dialogue/custom_student_preview.tres', 'assets/characters/custom_student/heroine_definition.tres',
    'tests/dialogue_presentation_tests.gd', 'PROJECT_PLAN.md', 'ARCHITECTURE.md', 'tests/TEST_RESULTS.md',
    'assets/characters/custom_student/README.md', 'assets/characters/custom_student/portraits/GENERATION.md'
)
if ($before.Count -ne $allowed.Count) { throw 'Unexpected portrait backup scope' }
# Validate everything before mutating any destination. Never remove newer assets.
foreach ($record in $before) {
    if ($record.path -cnotin $allowed) { throw "Unexpected path: $($record.path)" }
    $source = [IO.Path]::GetFullPath((Join-Path $backupRoot $record.path))
    $target = [IO.Path]::GetFullPath((Join-Path $projectPath $record.path))
    if (-not $source.StartsWith($backupRoot + '\', [StringComparison]::OrdinalIgnoreCase) -or
        -not $target.StartsWith($projectPath + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe portrait rollback path' }
    if ((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $record.sha256) { throw "Backup checksum failed: $($record.path)" }
    $known = @($record.sha256) + @($after | Where-Object { $_.path -ceq $record.path } | ForEach-Object { $_.sha256 })
    if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -notin $known) { throw "Unrecognized newer edit: $($record.path)" }
}
if (-not $VerifyOnly) {
    foreach ($record in $before) {
        Copy-Item -LiteralPath (Join-Path $backupRoot $record.path) -Destination (Join-Path $projectPath $record.path) -Force
    }
}
Write-Output "Portrait rollback $(if ($VerifyOnly) {'verified'} else {'restored'}): $($before.Count) files. New PNGs/review scene remain unreferenced. Reimport/restart Godot."
