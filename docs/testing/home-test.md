# Hopscot home test: Linux and Windows

This candidate is for **mouse and keyboard only**. Clipboard, files and Android are planned later. Linux targets KDE Plasma/Wayland with GTK; Windows is a portable x86-64 console app.

## Before starting

- Both devices must be on a trusted LAN without client/AP isolation. Record Wi-Fi versus Ethernet and display scaling.
- Keep a physical mouse connected to Windows for the first test. The current project documents an invisible Windows pointer when no physical mouse is attached.
- Stop any other Hopscot/lan-mouse daemon yourself before starting this candidate. They share legacy local IPC endpoints. Never terminate an unknown process just because a socket exists.
- Existing configuration and device identity are preserved. Linux uses `~/.config/hopscot`; Windows uses `%LOCALAPPDATA%\hopscot`. Do not delete or replace those directories to troubleshoot pairing.
- Do not enable autostart until recovery has passed. Test ordinary unelevated apps first.

## 1. Start both apps

Linux: start the installed **Hopscot** menu entry or run `hopscot`. Approve desktop portal prompts only for the session you intend to use. Keep the GTK window open.

For logs, launch from a terminal instead:

```sh
HOPSCOT_LOG_LEVEL=info hopscot 2>&1 | tee hopscot-linux.log
```

Windows: build with `docs/testing/ANTIGRAVITY-WINDOWS.md`, then run in PowerShell from the folder containing the executable:

```powershell
.\hopscot.exe daemon 2>&1 | Tee-Object -FilePath .\hopscot-windows.log
```

Leave that window open. Use a second terminal for CLI configuration. Press Ctrl+C in the daemon terminal to stop it normally.

## 2. Exchange public fingerprints

Linux:

```sh
hopscot cli fingerprint
```

Windows:

```powershell
.\hopscot.exe cli fingerprint
```

Verify each fingerprint on that device's own screen. On Linux authorize the Windows fingerprint:

```sh
read -r -p 'Verified Windows fingerprint: ' windows_fp
hopscot cli authorize-key windows "$windows_fp"
```

On Windows authorize Linux:

```powershell
$linuxFingerprint = Read-Host 'Verified Linux fingerprint'
.\hopscot.exe cli authorize-key linux $linuxFingerprint
```

Both directions check fingerprints in this candidate. The GUI's authorization dialog is another option, but compare fingerprints rather than blindly accepting a request. Never share `lan-mouse.pem` or portal tokens.

## 3. Configure reciprocal screen edges

Example layout: **Linux physically left, Windows physically right**. If your layout differs, select the matching edges instead.

On Linux, add Windows:

```sh
read -r -p 'Windows LAN IPv4 address: ' windows_ip
hopscot cli add-client --ips "$windows_ip"
hopscot cli list
```

Read the new client's ID from `list`, then:

```sh
read -r -p 'New Windows client ID: ' windows_id
hopscot cli set-position "$windows_id" right
hopscot cli activate "$windows_id"
hopscot cli save-config
```

On Windows, add Linux:

```powershell
$linuxIp = Read-Host 'Linux LAN IPv4 address'
.\hopscot.exe cli add-client --ips $linuxIp
.\hopscot.exe cli list
$linuxId = Read-Host 'New Linux client ID'
.\hopscot.exe cli set-position $linuxId left
.\hopscot.exe cli activate $linuxId
.\hopscot.exe cli save-config
```

Reuse existing entries when appropriate; don't create duplicates each run. IP addresses must come from the actual machines (`ip -4 addr` / `Get-NetIPAddress -AddressFamily IPv4`), not the sample config's addresses. Allow inbound UDP 4242 on the trusted/private network as needed. CLI IPC is local only.

## 4. Release before testing anything else

The default release chord is **left Ctrl + left Shift + left Alt + left Super/Windows**, held together on the controlling keyboard. A previously configured `release_bind` overrides this; read the startup log/GUI for the actual keys. Stop if you do not know the active release binding.

First cross to the other machine, then use that chord and confirm local control returns. If recovery does not work, stop testing and record the failure. Do not keep using a capture session that you cannot release.

## 5. Test matrix

Run each row in each direction: Linux→Windows and Windows→Linux. Keep a plain editor open for typing checks.

| Scenario | Expected behavior | Result |
|---|---|---|
| Edge crossing and return, repeated 20 times | Pointer switches and returns without manual reconnect | PENDING |
| Ordinary typing and held-key repeat | Correct characters/repeat; stops when key is released | PENDING |
| Shift/Ctrl/Alt/Meta combinations | No lost/stuck modifiers after switching | PENDING |
| Left/right/middle clicks and click-drag | Correct buttons and continuous drag | PENDING |
| Vertical and horizontal scrolling | Correct direction and usable response | PENDING |
| Release shortcut while controlling remote | Control returns to the sender | PENDING |
| Disconnect network while captured | Local input recovers; record measured recovery time | PENDING |
| Stop remote app while captured | No continuing key-repeat/stuck button; local recovery works | PENDING |
| Sleep/wake remote, then reconnect | Input becomes usable again; record recovery steps | PENDING |
| Plug/unplug a monitor; change scaling | Edges/layout remain correct or can be restored | PENDING |
| Restart both apps | Saved peers retained; note any portal prompt | PENDING |
| Unknown fingerprint | Peer rejected until explicitly verified/authorized | PENDING |
| Windows elevated app/UAC | Input is unsupported; daemon must remain responsive | PENDING |

Windows input refusal can disable emulation. Once back at an ordinary desktop, run:

```powershell
.\hopscot.exe cli enable-emulation
```

If capture itself is disabled, `cli enable-capture` is available on either OS. These commands are recovery controls, not evidence the original failure is fixed.

## Evidence

For every test record the date, full source commit, executable SHA-256, machine/OS, active app, direction, network, display arrangement/scaling, observed behavior, recovery duration and logs. Report empty test suites as zero tests. Record failures alongside successes. Remove sensitive typed content from any shared logs; use simple test text.
