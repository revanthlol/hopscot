# Hopscot Roadmap: Polish, Layout & Pairing Upgrades

Status: **Planned** (do not build until current Linux <-> Windows baseline fixes and binary releases are verified).

This roadmap captures the next-phase improvements identified after live Linux (KDE Plasma Wayland) <-> Windows 11 testing and comparison with Beamer (GPL-3.0). Hopscot keeps its **peer-to-peer bidirectional architecture** (either desktop can control the other) while adopting the UX, alignment, visual feedback, and pairing improvements below in pure Rust without mocked backends.

> License & attribution note: Hopscot is GPL-3.0-or-later, derived from `lan-mouse` by `feschber`. Any algorithms or overlay/protocol designs adapted from GPL-3.0 references (including Beamer) must preserve attribution and remain pure Rust implementations compatible with GPL-3.0-or-later.

---

## Current Baseline (Milestone 1 — Active Now)

- Bidirectional Linux <-> Windows input sharing over DTLS/UDP (`4242`)
- Raw Input (`WM_INPUT`) + non-blocking hooks on Windows capture
- Sub-pixel accumulation, normal-mode UIPI auto-recovery, and UIPI-blocked edge escape (`ProtoEvent::Leave` after ~120 px swipe back toward the peer edge)
- Optional elevated Windows task (`scripts/windows-elevated-mode.ps1 -Enable`) for controlling Admin windows directly
- `libei` edge overshoot clamping on KDE/Wayland release
- Prebuilt GTK4 GUI release ZIP for Windows + Linux binaries/tarball/`.deb`

---

## Phase A: Proportional Edge Crossing & Alignment Offsets

**Problem:** `ProtoEvent::Enter(Position)` currently sends only the edge enum (`Left`/`Right`/`Top`/`Bottom`) without the normalized position along that edge, causing the cursor to appear wherever it last sat on the receiving screen.

### Scope
1. Extend `lan-mouse-proto`:
   - Add `ProtoEvent::EnterAt { pos: Position, offset_q16: u16 }` (normalized `0.0..=1.0` position along the crossed edge).
   - Keep `ProtoEvent::Enter(Position)` decoding/fallback so older peers remain compatible (`Hello` capability or harmless skip).
2. Geometry & landing math:
   - Map `(cursor_pos, origin_monitor_rect)` -> normalized edge `fraction` (`0.0..=1.0`), adjusted by configured alignment offset between the two screens.
   - Apply corner clearance (`~10 px` away from perpendicular edges) on landing so diagonal crossings do not trigger an adjacent edge barrier immediately.
3. OS landing backends:
   - **Windows:** place cursor via `SetCursorPos` in `input-emulation/src/windows.rs` when `EnterAt` arrives before replaying relative motion.
   - **Linux Wayland (`libei`):** use `input_capture.release(..., set_cursor_position)` when returning to local capture, and evaluate `libei` `pointer_absolute` device support (if exported by the compositor portal) for incoming `EnterAt` warps.

### Verification Gate
- Real two-laptop test between mismatched resolutions/scaling (`1920x1080` <-> different DPI/resolution) confirming crossing at top/middle/bottom arrives proportionally at the same visual height.

---

## Phase B: Visual Screen Arrangement Editor

**Problem:** Editing `left`/`right`/`top`/`bottom` dropdowns per client does not express vertical/horizontal screen alignment offsets visually.

### Scope
1. Extend `config.toml` (`ConfigClient` in `src/config.rs`) and `lan-mouse-ipc`:
   - Add `offset: f32` (default `0.0`, normalized alignment shift along the shared edge) per client.
2. GTK4 Canvas (`lan-mouse-gtk`):
   - Add a `ScreenArrangement` (`gtk::DrawingArea` + `gtk::GestureDrag`) widget representing the local display in the center and each configured peer snapped cleanly to `left`/`right`/`top`/`bottom` edges with live drag-to-reposition and offset snapping.
   - Keep the existing client list/dropdowns synchronized for keyboard/accessibility parity.

*(Planned later UI revamp: port the same `ScreenArrangement` state model into `egui` when unifying the GUI across Windows and Linux.)*

### Verification Gate
- Dragging a remote screen box updates `config.toml`, IPC state, and active barrier coordinates without restarting the daemon.

---

## Phase C: Edge Crossing Animations

**Problem:** Crossing between screens has no immediate visual indicator at the screen border when control leaves or arrives.

### Scope
1. Crossing event feed from `Service`:
   - Emit edge flash metadata (`pos`, normalized `offset`, `direction: Enter | Leave`) to the UI/overlay layer.
2. **Windows overlay:**
   - Dedicated borderless transparent click-through Win32 layered window (`CreateWindowExW` with `WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOOLWINDOW | WS_EX_TOPMOST | WS_EX_NOACTIVATE`), rendered on an animation timer along the active screen edge without stealing window focus.
3. **Linux Wayland overlay:**
   - Optional `gtk4-layer-shell` transparent overlay anchored to the crossed monitor edge with an empty pointer `cairo::Region` for click-through passthrough; degrade cleanly if the compositor disables layer-shell or on X11.

### Verification Gate
- Live crossing tests on KDE Plasma 6 Wayland and Windows 11 confirming smooth edge animation with **zero focus steal**, **zero click blocking**, and no extra crossing bounce.

---

## Phase D: 1-Minute Pairing Code + IP/Port UX

**Problem:** Manual pairing requires copying 64-character SHA-256 certificate fingerprints between laptops.

### Scope
1. Ephemeral 60-second pairing session over the existing Hopscot network stack:
   - Generating device displays its **LAN IP(s)**, **Port (`4242`)**, and a **6-digit time-limited code** (valid `60s`, rate-limited against brute force).
   - Connecting device enters `IP + Port + 6-digit code`.
   - Both sides run a committed key-agreement / Short Authentication String (SAS) or SPAKE2-style exchange bound to their local DTLS certificate fingerprints, mutually pinning the verified SHA-256 fingerprints into `authorized_fingerprints` automatically.
   - Manual SHA-256 fingerprint authorization stays available for headless/automated setups.
2. UI & CLI integration:
   - Guided pairing dialog in `lan-mouse-gtk` + `hopscot cli pair` / `hopscot cli accept-pair`.

### Verification Gate
- Unit tests proving expired codes (`>60s`), wrong codes, and certificate mismatch fail closed without authorizing keys; live Linux <-> Windows pairing test on a fresh config.

---

## Phase E: Post-Core Milestones (Already Deferred)

1. Desktop-to-desktop **clipboard text sync** (explicit loop suppression, UTF-8, toggleable)
2. Explicit **LAN file transfer** (evaluate embedding `localsend` HTTP/crypto core separate from input loop)
3. **Cross-platform `egui` GUI** revamp (replacing per-OS GTK4 packaging complexity while keeping Wayland/Windows backend guarantees)
4. **macOS (`darwin`)** real-hardware verification and release re-enablement
5. **Android** feasibility prototype (desktop -> phone controller only after desktop milestones are complete)
