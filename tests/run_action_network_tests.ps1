param([string]$Godot = "$PSScriptRoot\..\.tools\godot\Godot_v4.8-stable_win64_console.exe", [switch]$DebugSession)
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path "$PSScriptRoot\..").Path
$enginePath = (Resolve-Path $Godot).Path
$resultsPath = Join-Path $projectPath 'test-results'
New-Item -ItemType Directory -Path $resultsPath -Force | Out-Null
$processes = [System.Collections.Generic.List[object]]::new()
function Start-ActionProbe([string]$role) {
    $prefix = if ($DebugSession) { 'debug-action' } else { 'action' }
    $stdout = Join-Path $resultsPath "$prefix-$role.stdout.log"
    $stderr = Join-Path $resultsPath "$prefix-$role.stderr.log"
    $engineLog = Join-Path $resultsPath "$prefix-$role.engine.log"
    $arguments = "--headless --path `"$projectPath`" --log-file `"$engineLog`" -- --action-test-role $role --test-port 24681"
    if ($DebugSession) { $arguments += ' --debug-session' }
    $process = Start-Process -FilePath $enginePath -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $processes.Add(@{ Process = $process; Name = $role; Out = $stdout; Err = $stderr })
}
try {
    Start-ActionProbe 'host'
    Start-Sleep -Milliseconds 700
    Start-ActionProbe 'client'
    Start-Sleep -Seconds 6
    Start-ActionProbe 'observer'
    foreach ($entry in $processes) {
        if (-not $entry.Process.WaitForExit(30000)) { throw "Timeout: $($entry.Name)" }
        $output = Get-Content -LiteralPath $entry.Out -Raw
        $errors = Get-Content -LiteralPath $entry.Err -Raw
        if ($entry.Process.ExitCode -ne 0 -or $output -notmatch 'TEST_COMPLETE' -or $errors -match 'SCRIPT ERROR|TEST_FAIL|ERROR:') {
            throw "Failed: $($entry.Name)`n$output`n$errors"
        }
        Write-Output "$($entry.Name): PASS"
    }
    Write-Output 'All action multiplayer tests passed.'
} finally {
    foreach ($entry in $processes) {
        if (-not $entry.Process.HasExited) { Stop-Process -Id $entry.Process.Id }
    }
}
