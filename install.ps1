# Install git-purge from GitHub releases (Windows).
#
#   irm https://raw.githubusercontent.com/bograh/git-purge/main/install.ps1 | iex
#
# Environment:
#   GIT_PURGE_VERSION      release tag to install, e.g. v0.2.0 (default: latest)
#   GIT_PURGE_INSTALL_DIR  where to put the binary (default: %LOCALAPPDATA%\Programs\git-purge)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$repo = 'bograh/git-purge'
$bin = 'git-purge'
$version = if ($env:GIT_PURGE_VERSION) { $env:GIT_PURGE_VERSION } else { 'latest' }
$installDir = if ($env:GIT_PURGE_INSTALL_DIR) { $env:GIT_PURGE_INSTALL_DIR } else { Join-Path $env:LOCALAPPDATA 'Programs\git-purge' }

$arch = switch ($env:PROCESSOR_ARCHITECTURE) {
    'AMD64' { 'amd64' }
    'ARM64' { 'arm64' }
    default { throw "Unsupported architecture: $($env:PROCESSOR_ARCHITECTURE)" }
}

if ($version -eq 'latest') {
    $base = "https://github.com/$repo/releases/latest/download"
} else {
    if (-not $version.StartsWith('v')) { $version = "v$version" }
    $base = "https://github.com/$repo/releases/download/$version"
}

$archive = "${bin}_windows_${arch}.zip"
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $tmp | Out-Null

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Write-Host "Downloading $archive ($version)..."
    Invoke-WebRequest -UseBasicParsing -Uri "$base/$archive" -OutFile (Join-Path $tmp $archive)
    Invoke-WebRequest -UseBasicParsing -Uri "$base/checksums.txt" -OutFile (Join-Path $tmp 'checksums.txt')

    $line = Get-Content (Join-Path $tmp 'checksums.txt') | Where-Object { ($_ -split '\s+')[1] -eq $archive }
    if (-not $line) { throw "No checksum listed for $archive" }
    $expected = ($line -split '\s+')[0].ToLower()
    $actual = (Get-FileHash -Algorithm SHA256 (Join-Path $tmp $archive)).Hash.ToLower()
    if ($expected -ne $actual) { throw "Checksum mismatch for $archive" }

    Expand-Archive -Path (Join-Path $tmp $archive) -DestinationPath $tmp -Force
    New-Item -ItemType Directory -Path $installDir -Force | Out-Null
    Copy-Item -Path (Join-Path $tmp "$bin.exe") -Destination (Join-Path $installDir "$bin.exe") -Force
} finally {
    Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}

$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
$parts = @($userPath -split ';' | Where-Object { $_ })
if ($parts -notcontains $installDir) {
    [Environment]::SetEnvironmentVariable('Path', (($parts + $installDir) -join ';'), 'User')
    $env:Path = "$env:Path;$installDir"
    Write-Host "Added $installDir to your user PATH (open a new terminal to pick it up)."
}

$installed = & (Join-Path $installDir "$bin.exe") version
Write-Host "Installed $installed to $installDir\$bin.exe"
Write-Host 'Run it with: git purge'
