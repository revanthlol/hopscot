# Antigravity prompt: build and test Hopscot on Windows

Paste this document into Antigravity on the Windows machine. It authorizes building this candidate and preparing a portable test app, not merging branches or implementing later features.

## Project and source

Repository: **https://github.com/revanthlol/hopscot**

Branch: **input-test-2026-12-07**

For a standard build-and-install from ordinary 64-bit Windows PowerShell:

```powershell
curl.exe -fsSL https://raw.githubusercontent.com/revanthlol/hopscot/input-test-2026-12-07/scripts/install-windows.ps1 -o "$env:TEMP\hopscot-install.ps1"
if ($LASTEXITCODE -eq 0) { powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:TEMP\hopscot-install.ps1" }
```

This clones into `%LOCALAPPDATA%\Hopscot\source`, runs the scoped build/tests,
installs into `%LOCALAPPDATA%\Programs\Hopscot` and creates a Start-menu shortcut.
It checks and installs missing Git, Rust MSVC and Visual Studio C++ Build Tools/
Windows SDK, bootstrapping WinGet if needed. Approve the C++ installer UAC prompt;
the first setup may download several gigabytes. It does not enable autostart or
replace existing pairing configuration. Manual steps below remain useful for
diagnosis. If setup requires a reboot, restart and rerun the same command.

This is a candidate for testing seamless mouse and keyboard sharing with the Linux laptop. It includes prepared portal-token persistence, fail-fast Windows SendInput handling, outgoing peer fingerprint verification, and `hopscot cli fingerprint` for console pairing. It is not a completed hardware validation or a production release.

Use this branch, not `main`, `rename-hopscot` or any individual PR branch. Read `AGENTS.md`, this document, `docs/testing/home-test.md` and `docs/plans/2026-12-07-hopscot-roadmap.md` fully before making changes. The current user's instructions supersede older project scope restrictions where explicitly authorized: plan the later features, but implement only fixes necessary for this input-sharing test.

## Rules

- Keep the existing Rust implementation, protocol, crypto and upstream attribution. Do not replace it with a different app.
- Build Windows without GTK for now. This produces a console app, not a GUI installer. Do not install GTK, Flutter or LocalSend for this milestone.
- Do not implement clipboard, file transfer, Android, macOS changes, discovery, Windows services, elevated-window/UAC control or a new GUI.
- Do not merge, force-push, reset an existing checkout, overwrite existing pairing/configuration, or upload certificates/tokens. Preserve the release shortcut.
- Do not claim Linux↔Windows works until both machines are physically available and the test is run. Build/CLI success is not input validation.
- Diagnose build failures before changing source. Report missing SDK/compiler/network access; do not change Cargo.lock or dependency versions just to silence setup errors.
- Run Hopscot unelevated for normal testing. An elevated terminal may be used separately for a narrowly scoped firewall rule if necessary; do not disable the firewall.

## 1. Get the candidate

In a new directory:

```powershell
git clone --branch input-test-2026-12-07 --single-branch https://github.com/revanthlol/hopscot.git
Set-Location hopscot
git status --short
git rev-parse HEAD
```

If the branch is unavailable, stop and report that fact. Do not silently build `main`. Use the supplied Windows build kit's Git bundle only if provided: clone `hopscot-input-test.bundle` with the same `--branch` command, then compare HEAD with `SOURCE-STATE.json` in the kit. The bundle is an offline source fallback, not a precompiled Windows app. Cargo dependencies may still need internet.

If a checkout already exists, inspect its branch, status and remotes. Use a separate directory when it contains unrelated changes. Confirm the candidate commit matches the Linux handoff's `SOURCE-STATE.json` before comparing results.

## 2. Verify build prerequisites

```powershell
git --version
rustc -Vv
cargo --version
Get-Command cl.exe -ErrorAction SilentlyContinue
```

Use an x86-64 Rust MSVC toolchain and Visual Studio Build Tools with the Desktop development with C++ workload and Windows SDK. Run the build in Developer PowerShell when the compiler environment needs initialization. Inspect installed tools before requesting installation. If prerequisites are missing, report exactly what to install and obtain any system-install approval required by this machine's policy. Do not use GNU/MSVC mixed-linker workarounds.

## 3. Build the portable app

```powershell
powershell -NoProfile -File .\scripts\build-windows.ps1
```

The script runs scoped tests, builds the release app and checks help/version/fingerprint-command parsing before packaging. Expected outputs:

```text
dist\windows\hopscot.exe
dist\windows\README.md
dist\windows\SHA256SUMS.txt
dist\hopscot-windows-x86_64.zip
dist\windows-build.log
```

If PowerShell execution policy blocks the script, report it rather than silently changing machine policy. The underlying commands are:

```powershell
cargo test --locked --no-default-features --lib -p hopscot -p lan-mouse-cli
if ($LASTEXITCODE -ne 0) { throw 'Tests failed' }
cargo build --release --locked --no-default-features
if ($LASTEXITCODE -ne 0) { throw 'Build failed' }
.\target\release\hopscot.exe --version
.\target\release\hopscot.exe --help
.\target\release\hopscot.exe cli fingerprint --help
```

There is a known pre-existing formatting mismatch in `lan-mouse-gtk/src/macos_privacy.rs` with the current Linux formatter. Do not sweep unrelated code to make a whole-repository format check green. Check changed Rust files explicitly if you edit them.

## 4. Prepare the machine, then pair at home

Follow `docs/testing/home-test.md`. Start the daemon in a visible unelevated PowerShell window and leave it open:

```powershell
Set-Location dist\windows
$env:HOPSCOT_LOG_LEVEL = 'info'
.\hopscot.exe daemon 2>&1 | Tee-Object -FilePath .\hopscot-windows.log
```

In a second PowerShell window in that same folder:

```powershell
.\hopscot.exe cli fingerprint
.\hopscot.exe cli list
```

The fingerprint is public; the PEM file also contains a private key and must never be copied into chat/logs. Verify fingerprints directly on both machines before authorizing them. Configure reciprocal edges, check returned client IDs, save the configuration, and test the local release shortcut before crossing the edge. Do not guess the other machine's IP address or fingerprint.

If Windows needs an inbound rule, use Windows Security's Private-network app permission or a separate elevated PowerShell with the real executable path:

```powershell
$exe = (Resolve-Path .\hopscot.exe).Path
New-NetFirewallRule -DisplayName 'Hopscot home test UDP' -Direction Inbound -Action Allow -Program $exe -Protocol UDP -LocalPort 4242 -Profile Private -RemoteAddress LocalSubnet
```

Check for an existing matching rule first. Run this from the executable's actual directory; do not paste an invented path. No inbound LAN permission is needed for the local CLI's loopback IPC port 5252. Keep the network private/trusted.

## 5. Tests and report

Record: commit, executable SHA-256, Windows version, Linux desktop/session, physical input device, display arrangement/scaling, network type, test direction, expected behavior, observed behavior and log location.

Run the home checklist for Linux→Windows and Windows→Linux when the laptop is available. Include typing/modifiers, repeat, clicks/dragging/scroll, repeated edge return, local release, network loss, restart and sleep/wake. Windows UAC/elevated windows/lock screens are unsupported destinations. If Windows refuses injection, verify the daemon stays responsive and use `hopscot.exe cli enable-emulation` to recover after returning to a normal desktop.

Write a dated result file in `hopscot-notes` next to the checkout. Mark unavailable tests PENDING. If source changes are required, explain the reproduced cause, make the smallest fix on this candidate branch and record the new commit and checksum; flag that Linux may need rebuilding from the same source. Do not merge into `main`.

Return the Windows ZIP path, build/test results with counts, exact source commit, fingerprint-pairing readiness, and every unverified hardware case.
