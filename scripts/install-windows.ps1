$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitProcess) {
    throw 'Run this installer in 64-bit Windows PowerShell.'
}

$repo = 'https://github.com/revanthlol/hopscot.git'
$branch = 'input-test-2026-12-07'
$source = Join-Path $env:LOCALAPPDATA 'Hopscot\source'
$destination = Join-Path $env:LOCALAPPDATA 'Programs\Hopscot'
$cargoBin = Join-Path $env:USERPROFILE '.cargo\bin'
function Update-ProcessPath {
    $env:PATH = "$cargoBin;$([Environment]::GetEnvironmentVariable('PATH', 'Machine'));$([Environment]::GetEnvironmentVariable('PATH', 'User'));$env:PATH"
}
function Install-BuildTool([string]$Id, [string[]]$Extra = @()) {
    if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
        # Microsoft's supported bootstrap, scoped to the current user.
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Install-PackageProvider -Name NuGet -Force -Scope CurrentUser | Out-Null
        Install-Module Microsoft.WinGet.Client -Repository PSGallery -Scope CurrentUser -Force
        Import-Module Microsoft.WinGet.Client
        Repair-WinGetPackageManager -Force -Latest
        Update-ProcessPath
    }
    Write-Host "Installing missing build prerequisite: $Id"
    & winget.exe install --id $Id --exact --source winget --accept-package-agreements --accept-source-agreements @Extra
    if ($LASTEXITCODE -ne 0) { throw "Installation of $Id failed. If a reboot was requested, restart Windows and rerun this script." }
    Update-ProcessPath
}
Update-ProcessPath
if (-not (Get-Command git.exe -ErrorAction SilentlyContinue)) {
    Install-BuildTool 'Git.Git' @('--silent', '--scope', 'user')
}

$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vs = $null
if (Test-Path $vswhere) {
    $vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
}
$sdk = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\Lib\*\um\x64\kernel32.lib'
$ucrt = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\Lib\*\ucrt\x64\ucrt.lib'
if (-not $vs -or -not (Test-Path $sdk) -or -not (Test-Path $ucrt)) {
    Install-BuildTool 'Microsoft.VisualStudio.2022.BuildTools' @('--force', '--override', '--wait --passive --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended')
    $vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
}
if (-not $vs -or -not (Test-Path $sdk) -or -not (Test-Path $ucrt)) { throw 'C++ tools or Windows SDK are still unavailable. Finish setup/reboot, then rerun.' }
Import-Module (Join-Path $vs 'Common7\Tools\Microsoft.VisualStudio.DevShell.dll')
Enter-VsDevShell -VsInstallPath $vs -SkipAutomaticLocation -DevCmdArguments '-arch=x64 -host_arch=x64'

if (-not (Get-Command rustup.exe -ErrorAction SilentlyContinue)) {
    Install-BuildTool 'Rustlang.Rustup' @('--silent')
}
$toolchains = & rustup.exe toolchain list
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect Rust toolchains.' }
if (-not ($toolchains -match '^stable-x86_64-pc-windows-msvc(?:\s|$)')) {
    & rustup.exe toolchain install stable-x86_64-pc-windows-msvc --profile minimal
    if ($LASTEXITCODE -ne 0) { throw 'Rust MSVC toolchain installation failed.' }
}
$env:RUSTUP_TOOLCHAIN = 'stable-x86_64-pc-windows-msvc'

if (Test-Path $source) {
    $origin = & git -C $source remote get-url origin
    if ($LASTEXITCODE -ne 0 -or $origin -ne $repo) { throw "Unrecognized source directory: $source" }
    $currentBranch = & git -C $source branch --show-current
    if ($LASTEXITCODE -ne 0 -or $currentBranch -ne $branch) { throw "Source is not on $branch; leaving it unchanged." }
    $changes = & git -C $source status --porcelain
    if ($LASTEXITCODE -ne 0 -or $changes) { throw 'Source has local changes; save them before rerunning the installer.' }
    & git -C $source pull --ff-only origin $branch
    if ($LASTEXITCODE -ne 0) { throw 'Could not update the source without rewriting local history.' }
} else {
    & git clone --branch $branch --single-branch $repo $source
    if ($LASTEXITCODE -ne 0) { throw 'Source download failed.' }
}

& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $source 'scripts\build-windows.ps1')
if ($LASTEXITCODE -ne 0) { throw 'Build or tests failed; the installed app was not changed.' }

New-Item -ItemType Directory -Force -Path $destination | Out-Null
try {
    Copy-Item (Join-Path $source 'dist\windows\*') $destination -Force
} catch {
    throw "Could not install the files. Close any running Hopscot instance and retry. $($_.Exception.Message)"
}
$menu = Join-Path ([Environment]::GetFolderPath('Programs')) 'Hopscot.lnk'
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($menu)
$shortcut.TargetPath = Join-Path $destination 'hopscot.exe'
$shortcut.Arguments = 'daemon'
$shortcut.WorkingDirectory = $destination
$shortcut.Description = 'Hopscot mouse and keyboard sharing'
$shortcut.Save()
Write-Host "Installed Hopscot to $destination. Launch Hopscot from the Start menu."
Write-Host 'This is the console test app. No autostart enabled; existing pairing/configuration preserved.'
Write-Host "Pairing and tests: $(Join-Path $source 'docs\testing\home-test.md')"
