param(
    [ValidateSet('BeforeVar', 'PreFit', 'Current', 'HeadFix', 'SideHair', 'FluffyHair', 'VolumePhysics', 'Preset3704')][string]$Version = 'BeforeVar',
    [switch]$VerifyOnly
)
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path "$PSScriptRoot/..").Path
$checkpointPath = Join-Path $projectPath '.rollback/custom_student_pre_var_20261215'
$name = switch ($Version) { 'BeforeVar' { 'before' } 'PreFit' { 'pre_fit' } 'HeadFix' { 'head_fix' } 'SideHair' { 'side_hair' } 'FluffyHair' { 'fluffy_hair' } 'VolumePhysics' { 'volume_physics' } 'Preset3704' { 'preset_3704' } 'Current' { 'current' } }
$manifest = Get-Content -LiteralPath (Join-Path $checkpointPath "$name.json") -Raw | ConvertFrom-Json
$known = @{}
foreach ($variant in @('before', 'pre_fit', 'current', 'head_fix', 'side_hair', 'fluffy_hair', 'volume_physics', 'preset_3704')) {
    $path = Join-Path $checkpointPath "$variant.json"
    if (Test-Path -LiteralPath $path) {
        foreach ($record in (Get-Content -LiteralPath $path -Raw | ConvertFrom-Json).files) {
            if (-not $known.ContainsKey($record.path)) { $known[$record.path] = @() }
            $known[$record.path] += $record.sha256
        }
    }
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $checkpointPath "$name.zip"))
try {
    # Validate every path, checksum and existing edit before writing any file.
    foreach ($record in $manifest.files) {
        $targetPath = [IO.Path]::GetFullPath((Join-Path $projectPath $record.path))
        if (-not $targetPath.StartsWith($projectPath + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe checkpoint path' }
        if ($record.path -notlike 'assets/characters/custom_student/*' -and $record.path -notmatch '^(tools/[^/]+\.(py|gd)|tests/(rigged_heroine_tests|dialogue_presentation_tests|student_head_render_tests|hair_physics_tests|hair_motion_tests).gd|assets/dialogue/custom_student_preview.tres|scenes/characters/custom_student.tscn|src/character/(custom_student_preview|spring_hair|hair_chain_simulator|hair_spring_profile).gd)$') { throw 'Path outside character checkpoint scope' }
        $entry = $zip.GetEntry($record.path)
        if ($null -eq $entry) { throw "Missing archive entry: $($record.path)" }
        $stream = $entry.Open()
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $digest = [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-', '') } finally { $sha.Dispose(); $stream.Dispose() }
        if ($digest -ne $record.sha256) { throw "Archive checksum mismatch: $($record.path)" }
        if (-not $VerifyOnly -and (Test-Path -LiteralPath $targetPath)) {
            if ((Get-FileHash -LiteralPath $targetPath).Hash -notin $known[$record.path]) {
                throw "Newer edits detected; nothing written. Review manually: $($record.path)"
            }
        }
    }
    if ($VerifyOnly) { Write-Output "CHECKPOINT_VERIFIED $Version files=$($manifest.files.Count)"; return }
    foreach ($record in $manifest.files) {
        $targetPath = [IO.Path]::GetFullPath((Join-Path $projectPath $record.path))
        [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($targetPath)) | Out-Null
        $entry = $zip.GetEntry($record.path)
        $inputStream = $entry.Open()
        $tempPath = $targetPath + '.checkpoint-tmp'
        $outputStream = [IO.File]::Create($tempPath)
        try { $inputStream.CopyTo($outputStream) } finally { $outputStream.Dispose(); $inputStream.Dispose() }
        [IO.File]::Move($tempPath, $targetPath, $true)
    }
    Write-Output "RESTORED $Version files=$($manifest.files.Count). Reimport/restart Godot."
    Write-Output 'Newer unreferenced files are retained. Main game characters and Scene 03 are outside this checkpoint.'
} finally { $zip.Dispose() }
