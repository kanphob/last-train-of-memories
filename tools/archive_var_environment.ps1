param([string]$Source = 'C:/Users/User/Downloads/VaM_Updater (1)/AddonPackages')
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path "$PSScriptRoot/..").Path
$libraryPath = Join-Path $projectPath 'assets/library/var'
$rawPath = Join-Path $libraryPath 'source'
New-Item -ItemType Directory -Path $rawPath -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $rawPath '.gdignore'), '')
$names = @(Get-Content -LiteralPath (Join-Path $libraryPath 'environment_batch_2026_12_15.txt') | Where-Object { $_.Trim().Length -gt 0 })
if (@($names | Sort-Object -Unique).Count -ne $names.Count) { throw 'Duplicate package in source receipt' }
$total = 0L
foreach ($name in $names) {
    if ([IO.Path]::GetFileName($name) -ne $name) { throw 'Unexpected package name' }
    $total += (Get-Item -LiteralPath (Join-Path $Source $name)).Length
}
if ((Get-PSDrive -Name ([IO.Path]::GetPathRoot($projectPath).Substring(0,1))).Free -lt $total + 1GB) { throw 'Insufficient space for the archive' }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$records = @()
$index = 0
foreach ($name in $names) {
    $original = Join-Path $Source $name
    $destination = Join-Path $rawPath $name
    $sourceHash = (Get-FileHash -LiteralPath $original).Hash
    if (Test-Path -LiteralPath $destination) {
        if ((Get-FileHash -LiteralPath $destination).Hash -ne $sourceHash) { throw "Existing archive differs: $name" }
    } else {
        Copy-Item -LiteralPath $original -Destination $destination
        if ((Get-FileHash -LiteralPath $destination).Hash -ne $sourceHash) { throw "Copy checksum mismatch: $name" }
    }
    $zip = [IO.Compression.ZipFile]::OpenRead($destination)
    try {
        $metaEntry = $zip.GetEntry('meta.json')
        $meta = @{}
        if ($metaEntry) {
            $reader = [IO.StreamReader]::new($metaEntry.Open())
            try { $meta = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
        }
        $entries = @($zip.Entries | Where-Object { $_.Name.Length -gt 0 })
        $bundles = @($entries | Where-Object FullName -match '(?i)\.(assetbundle|unity3d|bundle|asset)$' | ForEach-Object FullName)
        $native = @($entries | Where-Object FullName -match '(?i)\.(glb|gltf|obj|fbx|dae|blend|stl)$' | ForEach-Object FullName)
        $scripts = @($entries | Where-Object FullName -match '(?i)\.(cs|cslist|dll|compute)$')
        $images = @($entries | Where-Object FullName -match '(?i)\.(png|jpe?g|hdr|exr|webp|tif|tiff)$')
        $category = if ($bundles.Count -gt 0) { 'Unity asset bundle' } elseif ($native.Count -gt 0) { '3D source' } elseif ($scripts.Count -gt 0) { 'VaM plugin/tool' } else { 'Preset/texture/data' }
        $records += [ordered]@{name=$name;source=$original;archive=('source/'+$name);sha256=$sourceHash;bytes=(Get-Item -LiteralPath $destination).Length;creator=$meta.creatorName;license=$meta.licenseType;category=$category;entry_count=$entries.Count;bundles=$bundles;native_models=$native;script_count=$scripts.Count;image_count=$images.Count;dependencies=$meta.dependencies;runtime_enabled=$false}
    } finally { $zip.Dispose() }
    $index++
    if ($index % 15 -eq 0) { Write-Output "Archived/verified $index / $($names.Count)" }
}
$manifest = [ordered]@{batch='2026-12-15';requested=$names.Count;archived=$records.Count;bytes=$total;executed_plugins=$false;packages=$records}
$manifest | ConvertTo-Json -Depth 15 | Set-Content -LiteralPath (Join-Path $libraryPath 'catalog.json') -Encoding utf8
$lines = @('# VAR asset library — 2026-12-15', '', "Archived **$($records.Count) user-supplied packages** ($([math]::Round($total/1GB,2)) GiB) with SHA256 verification. Original files were copied, not moved. Nothing in this library is enabled in gameplay.", '', 'Raw packages are in source/ behind .gdignore and kept locally outside Git. catalog.json records source paths, hashes, creators, declared licenses and package payloads. Unity bundles need conversion; VaM plugins require Godot implementations. Package presence does not establish conversion or runtime support.', '', '| Package | Payload | License | Bundles | Scripts |', '| --- | --- | --- | ---: | ---: |')
foreach ($record in $records) { $lines += "| $($record.name.Replace('|','\|')) | $($record.category) | $($record.license) | $($record.bundles.Count) | $($record.script_count) |" }
$lines | Set-Content -LiteralPath (Join-Path $libraryPath 'README.md') -Encoding utf8
Write-Output "VAR_ARCHIVE_COMPLETE count=$($records.Count) GiB=$([math]::Round($total/1GB,2))"
