$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
New-Item -ItemType Directory -Force -Path 'dist' | Out-Null
Start-Transcript -Path 'dist\windows-build.log' -Force
try {
    foreach ($tool in @('cargo', 'rustc', 'git')) {
        if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
            throw "Missing $tool. Read docs/testing/ANTIGRAVITY-WINDOWS.md."
        }
    }
    $rustInfo = rustc -Vv
    if ($LASTEXITCODE -ne 0 -or -not ($rustInfo -match '^host: x86_64-pc-windows-msvc$')) {
        throw 'Use native x86-64 Windows with the Rust MSVC toolchain and Windows SDK.'
    }
    $rustInfo
    git rev-parse HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Build from the Git checkout or supplied Git bundle.' }
    git status --short
    cargo test --locked --no-default-features --lib -p hopscot -p lan-mouse-cli
    if ($LASTEXITCODE -ne 0) { throw 'Scoped tests failed.' }
    cargo build --release --locked --no-default-features
    if ($LASTEXITCODE -ne 0) { throw 'Release build failed.' }
    foreach ($arguments in @(@('--version'), @('--help'), @('cli', 'fingerprint', '--help'))) {
        & '.\target\release\hopscot.exe' @arguments
        if ($LASTEXITCODE -ne 0) { throw "Smoke check failed: $arguments" }
    }
    $package = 'dist\windows'
    New-Item -ItemType Directory -Force -Path $package | Out-Null
    Copy-Item 'target\release\hopscot.exe' "$package\hopscot.exe" -Force
    Copy-Item 'LICENSE' "$package\LICENSE" -Force
    Copy-Item 'README.md' "$package\SOURCE-README.md" -Force
    Copy-Item 'docs\testing\home-test.md' "$package\README.md" -Force
    $commit = git rev-parse HEAD
    $dirty = @(git status --porcelain)
    @("commit=$commit", "dirty=$($dirty.Count -ne 0)", 'features=no-default-features', 'hardware-tested=false') |
        Set-Content "$package\BUILD-INFO.txt"
    $hash = (Get-FileHash "$package\hopscot.exe" -Algorithm SHA256).Hash.ToLowerInvariant()
    "$hash  hopscot.exe" | Set-Content "$package\SHA256SUMS.txt"
    Compress-Archive -Path "$package\*" -DestinationPath 'dist\hopscot-windows-x86_64.zip' -Force
    Write-Host 'Built dist\hopscot-windows-x86_64.zip. Hardware tests are still pending.'
} finally {
    Stop-Transcript
}
