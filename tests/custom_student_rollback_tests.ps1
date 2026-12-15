$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path "$PSScriptRoot/..").Path
$archivePath = Join-Path $projectPath 'assets/characters/scene03_custom/rollback/pre_rig'
$manifest = Get-Content -LiteralPath (Join-Path $archivePath 'manifest.json') -Raw | ConvertFrom-Json
foreach ($record in $manifest.original_files) {
    if ((Get-FileHash -LiteralPath (Join-Path $projectPath $record.path)).Hash -ne $record.sha256) {
        throw "Existing game asset changed: $($record.path)"
    }
    Write-Output "TEST_PASS unchanged_original $($record.path)"
}
$shaderPath = Join-Path $projectPath 'assets/shaders/soft_toon.gdshader'
$switchPath = Join-Path $projectPath 'tools/rollback_custom_student.ps1'
$cosmeticsHash = (Get-FileHash -LiteralPath (Join-Path $archivePath 'soft_toon_with_makeup.gdshader.snapshot')).Hash
try {
    & $switchPath -Mode RestoreBase
    if ((Get-FileHash -LiteralPath $shaderPath).Hash -ne (Get-FileHash -LiteralPath (Join-Path $archivePath 'soft_toon.gdshader.snapshot')).Hash) {
        throw 'Original shader rollback mismatch'
    }
    Write-Output 'TEST_PASS original_shader_restored'
} finally {
    & $switchPath -Mode EnableCosmetics
}
if ((Get-FileHash -LiteralPath $shaderPath).Hash -ne $cosmeticsHash) { throw 'Cosmetics restore mismatch' }
Write-Output 'TEST_PASS cosmetics_restored'
