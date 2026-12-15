param(
    [string]$Godot = "$PSScriptRoot\..\.tools\godot\Godot_v4.8-stable_win64_console.exe"
)
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path "$PSScriptRoot\..").Path
$enginePath = (Resolve-Path $Godot).Path
$resultsPath = Join-Path $projectPath 'test-results'
New-Item -ItemType Directory -Path $resultsPath -Force | Out-Null
$processes = [System.Collections.Generic.List[object]]::new()
function Start-Probe([string]$role, [int]$port, [string]$name) {
    $stdout = Join-Path $resultsPath "$name.stdout.log"
    $stderr = Join-Path $resultsPath "$name.stderr.log"
    $engineLog = Join-Path $resultsPath "$name.engine.log"
    $arguments = "--headless --path `"$projectPath`" --log-file `"$engineLog`" -- --test-role $role --test-port $port"
    $process = Start-Process -FilePath $enginePath -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $processes.Add(@{ Process = $process; Name = $name; Out = $stdout; Err = $stderr })
}
function Complete-Probes {
    foreach ($entry in $processes) {
        if (-not $entry.Process.WaitForExit(35000)) { throw "Timeout: $($entry.Name)" }
        $output = Get-Content -LiteralPath $entry.Out -Raw
        $errors = Get-Content -LiteralPath $entry.Err -Raw
        if ($entry.Process.ExitCode -ne 0 -or $output -notmatch 'TEST_COMPLETE' -or $errors -match 'SCRIPT ERROR|TEST_FAIL|ERROR:') {
            throw "Failed: $($entry.Name)`n$output`n$errors"
        }
        Write-Output "$($entry.Name): PASS"
    }
    $processes.Clear()
}
try {
    Start-Probe 'host' 24671 'movement-host'
    Start-Sleep -Milliseconds 800
    Start-Probe 'client' 24671 'movement-client'
    Complete-Probes
    Start-Probe 'capacity_host' 24672 'capacity-host'
    Start-Sleep -Milliseconds 700
    foreach ($index in 1..9) {
        Start-Probe 'capacity_client' 24672 "capacity-client-$index"
        Start-Sleep -Milliseconds 180
    }
    Start-Sleep -Milliseconds 1500
    Start-Probe 'overflow' 24672 'overflow-client'
    Complete-Probes
    Write-Output 'All ENet integration tests passed.'
} finally {
    foreach ($entry in $processes) {
        if (-not $entry.Process.HasExited) { Stop-Process -Id $entry.Process.Id }
    }
}
