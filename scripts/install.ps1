[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Tool,

    [string]$Target,

    [switch]$Force,

    [switch]$SmokeTest
)

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ToolRoot = Join-Path (Join-Path $RepoRoot 'tools') $Tool
$ManifestPath = Join-Path $ToolRoot 'tool.json'

if (-not (Test-Path -LiteralPath $ManifestPath)) {
    throw "Tool manifest not found: $ManifestPath"
}

$manifest = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json

if ([string]::IsNullOrWhiteSpace($Target)) {
    $Target = Join-Path (Join-Path $env:USERPROFILE 'Tools') $manifest.defaultDir
}
$Target = [IO.Path]::GetFullPath($Target)

foreach ($dir in @('bin', 'models', 'scripts', 'archives', 'downloads', 'logs')) {
    New-Item -ItemType Directory -Force -Path (Join-Path $Target $dir) | Out-Null
}

$cache = Join-Path (Join-Path $RepoRoot 'vendor') 'downloads'
New-Item -ItemType Directory -Force -Path $cache | Out-Null

Write-Host "Tool   : $($manifest.displayName) $($manifest.version)"
Write-Host "Target : $Target"
Write-Host "Cache  : $cache"
Write-Host ''

function Copy-WithRetry {
    param(
        [string]$Source,
        [string]$Destination,
        [int]$Attempts = 3
    )

    for ($i = 1; $i -le $Attempts; $i++) {
        try {
            Copy-Item -LiteralPath $Source -Destination $Destination -Force
            return
        } catch {
            if ($i -eq $Attempts) { throw }
            Start-Sleep -Milliseconds 500
        }
    }
}

function Get-ComponentFile {
    param($Component)

    $final = Join-Path $cache $Component.fileName

    if ((-not $Force) -and (Test-Path -LiteralPath $final)) {
        $hash = (Get-FileHash -LiteralPath $final -Algorithm SHA256).Hash
        if ($hash -eq $Component.sha256) {
            Write-Host "[cache] $($Component.fileName)"
            return $final
        }
        Write-Warning "Checksum mismatch in cache, removing: $($Component.fileName)"
        Remove-Item -LiteralPath $final -Force
    }

    $part = "$final.part"
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue

    foreach ($url in $Component.urls) {
        Write-Host "[download] $url"

        if (Test-Path -LiteralPath $part) {
            Remove-Item -LiteralPath $part -Force
        }

        $ok = $false
        if ($curl) {
            & $curl.Source -L --fail --retry 5 --retry-all-errors --connect-timeout 20 -C - -o $part $url
            if ($LASTEXITCODE -eq 0) { $ok = $true }
        } else {
            try {
                Invoke-WebRequest -Uri $url -OutFile $part -UseBasicParsing
                $ok = $true
            } catch {
                $ok = $false
            }
        }

        if ((-not $ok) -or (-not (Test-Path -LiteralPath $part))) {
            Write-Warning "Download failed: $url"
            continue
        }

        $hash = (Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash
        if ($hash -ne $Component.sha256) {
            Write-Warning "Checksum mismatch, deleting partial file: $($Component.fileName)"
            Remove-Item -LiteralPath $part -Force
            continue
        }

        Move-Item -LiteralPath $part -Destination $final -Force
        return $final
    }

    throw "All download sources failed for component '$($Component.name)'."
}

function Install-Component {
    param($Component, $Archive)

    $destRelative = $Component.dest
    if ([string]::IsNullOrWhiteSpace($destRelative)) {
        throw "Missing 'dest' for component '$($Component.name)'."
    }
    $dest = Join-Path $Target $destRelative

    if ($Component.kind -eq 'file') {
        $parent = Split-Path -Parent $dest
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
        Copy-WithRetry -Source $Archive -Destination $dest
        Write-Host "[install] $destRelative"
        return
    }

    $tmp = Join-Path $env:TEMP ('toolbox_' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null

    try {
        $zip = Join-Path $tmp 'package.zip'
        Copy-Item -LiteralPath $Archive -Destination $zip -Force
        Expand-Archive -LiteralPath $zip -DestinationPath $tmp -Force

        if ($Component.kind -eq 'zip-single') {
            $found = Get-ChildItem -LiteralPath $tmp -Recurse -File -Filter $Component.match | Select-Object -First 1
            if (-not $found) {
                throw "No file matched '$($Component.match)' in component '$($Component.name)'."
            }
            $parent = Split-Path -Parent $dest
            New-Item -ItemType Directory -Force -Path $parent | Out-Null
            Copy-WithRetry -Source $found.FullName -Destination $dest
            Write-Host "[install] $destRelative"
            return
        }

        $source = $tmp
        if ($Component.extractDir) {
            $source = Join-Path $tmp $Component.extractDir
        }
        if (-not (Test-Path -LiteralPath $source)) {
            throw "extractDir not found: $($Component.extractDir)"
        }

        New-Item -ItemType Directory -Force -Path $dest | Out-Null

        foreach ($pattern in $Component.include) {
            $files = Get-ChildItem -LiteralPath $source -File -Filter $pattern
            if (-not $files) {
                Write-Warning "No file matched '$pattern' in component '$($Component.name)'."
                continue
            }
            foreach ($file in $files) {
                Copy-WithRetry -Source $file.FullName -Destination (Join-Path $dest $file.Name)
                Write-Host "[install] $($Component.dest)/$($file.Name)"
            }
        }
    } finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}

foreach ($component in $manifest.components) {
    Write-Host "== $($component.name) $($component.version) =="
    $archive = Get-ComponentFile -Component $component
    Install-Component -Component $component -Archive $archive
}

foreach ($script in $manifest.scripts) {
    $source = Join-Path (Join-Path $ToolRoot 'scripts') $script
    Copy-WithRetry -Source $source -Destination (Join-Path (Join-Path $Target 'scripts') $script)
    Write-Host "[script] $script"
}

foreach ($component in $manifest.components) {
    $check = Join-Path $Target $component.dest
    if (-not (Test-Path -LiteralPath $check)) {
        throw "Install verification failed, missing: $check"
    }
}

if ($SmokeTest) {
    $exe = Join-Path $Target $manifest.smokeTest.exe
    Write-Host "[smoke] $exe $($manifest.smokeTest.args)"
    & $exe $manifest.smokeTest.args
    if ($LASTEXITCODE -ne 0) {
        throw "Smoke test failed with exit code $LASTEXITCODE."
    }
}

Write-Host ''
Write-Host "Install complete: $Target"
