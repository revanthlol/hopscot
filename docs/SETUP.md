# Hopscot Setup Guide (Windows & Linux)

Hopscot lets one mouse and keyboard control both **Linux** and **Windows** laptops in either direction (Windows <-> Linux, Linux <-> Linux, Windows <-> Windows) over an encrypted DTLS/UDP (`4242`) connection.

> Emergency release shortcut: **`Left Ctrl + Left Shift + Left Alt + Left Super`** (Windows key) always returns input back to the sending laptop.

---

## 1. Install Prebuilt Binaries (No Source Compiling Needed)

### Windows (GTK4 GUI)

**Option A — One-line PowerShell installer (easiest):**

Open **Windows PowerShell** (64-bit, standard user is fine) and run:

```powershell
irm https://github.com/revanthlol/hopscot/releases/latest/download/install-windows.ps1 | iex
```

This downloads the latest `hopscot-windows-x86_64.zip` from GitHub Releases, installs it to `%LOCALAPPDATA%\Programs\Hopscot`, creates a **Hopscot** Start Menu shortcut (launching the GTK4 GUI), prompts once to allow UDP port `4242` in Windows Firewall, and opens Hopscot.

**Option B — Manual ZIP:**

1. Download **`hopscot-windows-x86_64.zip`** from the [GitHub Releases](https://github.com/revanthlol/hopscot/releases) page.
2. Extract the entire ZIP to a folder (do **not** move `hopscot.exe` away from the `.dll` files).
3. Double-click **`hopscot.exe`** to open the GUI, or run `powershell -ExecutionPolicy Bypass -File .\install-windows.ps1` inside the extracted folder.

---

### Linux (Arch, KDE Plasma, Ubuntu, Debian, Fedora)

**Option A — Ubuntu / Debian (`.deb`):**

Download `hopscot_<version>_amd64.deb` (or `arm64`) from [GitHub Releases](https://github.com/revanthlol/hopscot/releases) and run:

```bash
sudo apt install ./hopscot_*_amd64.deb
```

**Option B — Arch / Fedora / any x86_64 or arm64 Linux (`.tar.gz`):**

Download **`hopscot-linux-x86_64.tar.gz`**, extract it, and run:

```bash
./install-linux.sh
```

This installs `~/.local/bin/hopscot`, desktop icon/menu entry, and a user systemd unit (`~/.config/systemd/user/hopscot.service`, not enabled automatically). Launch **Hopscot** from your application menu or run `~/.local/bin/hopscot`.

- On **Wayland** (KDE Plasma / GNOME), accept the OS **Input Capture** and **Remote Desktop** permission prompts on first run so Hopscot can send and receive input.

---

## 2. Firewall & Network Check (Crucial on a New Wi-Fi Network!)

Hopscot listens on **UDP port `4242`**. Most "stuck" or one-way setups on a new laptop happen because of Windows Firewall or Wi-Fi isolation.

### On Windows
1. Set your active Wi-Fi (or Ethernet) connection to **Private**, not Public:
   - **Settings -> Network & internet -> Wi-Fi (or Ethernet) -> Properties -> Network profile type -> Private**
2. Allow inbound UDP port `4242` (if skipped during install, run in **Administrator PowerShell**):
   ```powershell
   New-NetFirewallRule -DisplayName "Hopscot UDP 4242" -Direction Inbound -Action Allow -Protocol UDP -LocalPort 4242 -Program "$env:LOCALAPPDATA\Programs\Hopscot\hopscot.exe" -Profile Private,Domain -RemoteAddress LocalSubnet
   ```
   *(If you run `hopscot.exe` directly from an extracted Downloads folder, replace the `-Program` path with that folder's `hopscot.exe`.)*

### On Linux
- **UFW:** `sudo ufw allow 4242/udp`
- **firewalld:** `sudo firewall-cmd --add-port=4242/udp --permanent && sudo firewall-cmd --reload`

---

## 3. Pairing Two Laptops (2-Way Setup)

Open Hopscot on **both** laptops (`Host A` and `Host B`). Keep port `4242`.

1. **Find each laptop's LAN IP:**
   - Windows PowerShell: `(Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias Wi-Fi*).IPAddress`
   - Linux terminal: `ip -4 -brief addr`
2. **Exchange & Authorize Fingerprints (DTLS identity):**
   - In the Hopscot window on **Laptop A**, copy its **SHA-256 fingerprint** (`a1:b2:...`).
   - On **Laptop B**, add that fingerprint under **Authorized Keys** with a short label (e.g., `linux-laptop`).
   - Do the **reverse** too: copy **Laptop B's** fingerprint and add it to **Laptop A's Authorized Keys** (even if you only expect to send one way, returning control cleanly across the edge relies on both peers trusting each other).
3. **Add & Activate Peers with Opposite Edges:**
   - Suppose **Laptop B** sits to the **left** of **Laptop A**:
     - On **Laptop A**, add **Laptop B's IP** (`port 4242`), set position to **`Left`**, and toggle **Active**.
     - On **Laptop B**, add **Laptop A's IP** (`port 4242`), set position to **`Right`**, and toggle **Active**.
4. **Verify:** Slide your cursor off Laptop A's left edge -> it moves onto Laptop B; slide back off Laptop B's right edge -> it returns to Laptop A.

---

## 4. Windows Admin / UAC Windows Behavior

- **Normal mode (default):** Windows UIPI security prevents standard desktop apps from injecting clicks or keystrokes into elevated (**Run as Administrator**) windows. If an Admin window takes focus while you control Windows from Linux:
  - Input over that Admin window is blocked by Windows, but Hopscot keeps emulation alive and **recovers automatically** when focus returns to a normal window.
  - To return control to the sending laptop immediately while blocked over an Admin window, simply **swipe back ~120 px toward your sending laptop's edge** (or press `Left Ctrl + Left Shift + Left Alt + Left Super`).
- **Optional Elevated Mode:** If you deliberately want Hopscot to click/type inside Administrator windows on Windows, run this once from an **Administrator PowerShell**:
  ```powershell
  powershell -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\Programs\Hopscot\windows-elevated-mode.ps1" -Enable
  ```
  Switch back to normal unelevated mode anytime with `-Disable`. *(Note: the dimmed Windows UAC Secure Desktop prompt itself remains OS-isolated unless running as a Windows System service.)*

---

## 5. Direct Laptop-to-Laptop Ethernet Cable + Wi-Fi Together (Low-Latency Setup)

Wi-Fi often shows latency jitter spikes (`50–220 ms`) that make mouse movement feel choppy. Connecting a direct Ethernet cable between two laptops while keeping **both laptops on Wi-Fi for Internet** gives wired LAN latency (**< 1 ms, near-zero jitter**) without losing web access.

Modern Gigabit Ethernet ports support Auto-MDIX, so **any standard Cat5e/Cat6 cable** works (no crossover cable required).

### Recommended Static Setup (keeps Internet on Wi-Fi!)
Assign static private IPs on Ethernet **with an empty Default Gateway** so neither laptop tries to route Internet traffic through the cable:

1. **On Laptop A (e.g. Linux KDE NetworkManager):**
   - Edit `Wired connection` -> **IPv4** -> Method: **Manual**
   - Address: `10.99.0.1`, Prefix/Netmask: `24` (`255.255.255.0`), **Gateway: *(leave blank)***
   - Optional: enable *"Use this connection only for resources on its network"*
2. **On Laptop B (Windows 11/10):**
   - **Settings -> Network & internet -> Ethernet -> IP assignment -> Edit -> Manual -> IPv4 On**
   - IP address: `10.99.0.2`
   - Subnet mask: `255.255.255.0`
   - **Gateway: *(leave empty!)***
   - **CRITICAL:** Set the new `Unidentified network` Ethernet profile to **Private** (Admin PowerShell: `Get-NetConnectionProfile -InterfaceAlias "Ethernet*" | Set-NetConnectionProfile -NetworkCategory Private`), because Windows defaults no-gateway Ethernet links to `Public` and blocks UDP `4242`.
3. **In Hopscot:**
   - Set Laptop B's IP on Laptop A to **`10.99.0.2`**, and Laptop A's IP on Laptop B to **`10.99.0.1`** (keeping Wi-Fi connected on both for Internet).

### Trade-offs & Drawbacks of Direct Cable
- Requires an Ethernet port (or USB-C Ethernet adapter) and keeps a physical cable between the laptops.
- Windows frequently flags an unrouted direct Ethernet link as **Public Network** on first plug-in until changed to **Private**.
- **Never** enter a Gateway IP on the direct Ethernet adapter, or Windows/Linux may route Internet packets into the cable instead of Wi-Fi.
- Avoid leaving both NetworkManager DHCP (`Automatic`) without a manual/link-local setting on Linux: with no router on the cable, NetworkManager drops the interface after DHCP times out (~45s).

---

## 6. Quick Troubleshooting

- **Works on home Wi-Fi, fails on another Wi-Fi (hotel/college/mobile hotspot):**
  - Check **AP / Client Isolation**: many guest networks and some phone hotspots isolate devices from talking peer-to-peer over LAN. Test on a standard private Wi-Fi LAN, USB tethering, or a direct Ethernet cable.
  - Re-verify the new Wi-Fi SSID on Windows didn't reset back to **Public Network**.
- **Cursor invisible on Windows when controlled remotely:**
  - Windows hides the software mouse cursor if no physical mouse or active touchpad device is attached to that Windows machine. Connect any mouse/dongle (or use a laptop with built-in touchpad).
- **One laptop moves to the other, but cannot move back:**
  - Verify **both** laptops authorized each other's fingerprint, **both** added each other on opposite sides (`Left` <-> `Right`), and UDP `4242` is open inbound on **both** firewalls.
