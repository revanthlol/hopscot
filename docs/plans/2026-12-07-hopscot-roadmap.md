# Hopscot implementation plan

> Execution guidance: use `/home/rev/.agents/skills/collaboration/executing-plans/SKILL.md` task by task. A phase is complete only when its acceptance checks have evidence.

**Goal:** Use a Linux, Windows or macOS computer's physical mouse and keyboard to control neighboring computers and, later, an Android device. Add text clipboard synchronization and file transfer after desktop input sharing is reliable.

**Architecture:** Preserve the existing Rust service, shared input model, OS capture/emulation backends, local GTK/CLI frontends and DTLS-over-UDP input channel. Keep bulk transfer work separate from input processing. Later clipboard, file-transfer and Android work extends the product behind explicit capability and permission checks rather than assuming every peer supports every feature.

**Tech stack:** Rust, Tokio, GTK4/libadwaita, CLI, TOML; KDE Wayland portals/libei; Win32 input hooks/SendInput; Core Graphics on macOS. Evaluate LocalSend's Rust core for file transfers. Android input implementation remains a feasibility decision.

**Scope agreed in this conversation:** Desktop input first; text clipboard and file transfer later; Android primarily receives control from a computer and may expose fewer features. Same-OS as well as mixed-OS desktop pairings are targets. No current claim that all pairings work.

## Phase 0: reproducible home-test builds, now

### Task 0.1: preserve the baseline and prepare one candidate

Files: existing `input-capture/src/libei.rs`, `input-emulation/src/windows.rs`, `src/connect.rs`, `src/service.rs`; supporting evidence in `../hopscot-notes/`.

1. Record branch, full commit, clean/dirty state and Rust version.
2. Start an isolated worktree from `pr-515-hopscot` (`999c4b3676a2d032eb8fc8d52a8af0530752b4ed`). This includes portal restore-token persistence and private token permissions.
3. Apply the already prepared Windows fail-fast patch from `pr-516-hopscot` and outgoing peer-verification patch from `pr-533-hopscot` as **uncommitted candidate changes**, retaining a patch and source identifiers.
4. Do not merge those branches or modify `main`. Their combined hardware behavior is unverified.
5. Keep the existing protocol and cryptographic implementation; no new crypto design or unrelated backend changes in this task.

### Task 0.2: make Windows console pairing usable

Files: `lan-mouse-cli/src/lib.rs`; test in its existing crate.

1. Add a regression check that `hopscot cli fingerprint` parses; run it before implementation and observe failure.
2. Reuse `FrontendRequest::Sync` and `FrontendEvent::PublicKeyFingerprint` to display this device's public fingerprint, with a bounded wait and an error on missing response.
3. Run the CLI test and a daemon/IPC smoke check with isolated dummy backends. Never print or package the certificate's private key.

### Task 0.3: produce and inspect artifacts

1. Linux/KDE release:

   ```sh
   cargo build --release --locked --no-default-features \
     --features gtk,libei_capture,libei_emulation,rdp_emulation
   ```

2. Windows x86-64 native release, from a machine with the Rust MSVC toolchain and Visual Studio C++/Windows SDK installed:

   ```powershell
   cargo build --release --locked --no-default-features
   ```

3. Prefer the native Windows build over manufacturing a binary with an incomplete cross toolchain. If blocked, report the missing component and provide the exact source bundle/native build script; do not label that an executable.
4. Run `--version`, `--help` and CLI command help; inspect Linux shared libraries and Windows imported DLLs when an executable exists.
5. Package the executable, license, attribution, setup guide, source/patch identification and SHA-256 checksums. Do not include certificates, portal tokens, user configs or build caches.

### Task 0.4: document the first test session

Files: `docs/testing/home-test.md`; new dated results under `../hopscot-notes/`.

1. Configure both devices explicitly, with reciprocal screen edges and manually verified fingerprints.
2. Confirm the release chord before moving to a remote device.
3. Test Linux to Windows and Windows to Linux using ordinary, non-elevated desktop apps.
4. Record each result with machine, OS/session, binary checksum, display layout/scaling and Wi-Fi/Ethernet details.

Acceptance: actual binaries are distinguished from source-only handoffs; the user has executable setup steps and a pending hardware checklist. A build passing does not close Phase 1.

## Phase 1: reliable desktop mouse and keyboard

### Task 1.1: establish the Linux/Windows baseline

Files to investigate only after a reproduced failure: `src/capture.rs`, `src/emulation.rs`, `src/connect.rs`, `input-capture/src/libei.rs`, `input-capture/src/windows.rs`, `input-capture/src/windows/event_thread.rs`, `input-emulation/src/windows.rs`.

1. Run one configured edge with one peer first.
2. Test pointer movement, left/right/middle click, drag, vertical/horizontal scrolling, ordinary typing, key repeat and Ctrl/Shift/Alt/Meta combinations.
3. Cross the edge and return repeatedly in both directions. Repeat with each computer's physical keyboard/mouse as the controller.
4. Test mixed display sizes and scaling, then monitor connect/disconnect.
5. If a case fails, record exact input, active app, direction and logs. Trace all callers before changing shared input code; add a regression test for logic that can be tested without hardware.

### Task 1.2: recovery and trust

Files: the same pipeline plus `input-emulation/src/lib.rs`, `input-emulation/src/error.rs`, `src/listen.rs`, `src/service.rs` and CLI recovery controls.

1. Test release chord, remote app exit, network loss, sleep/wake and restart.
2. Check held modifiers/buttons and key-repeat tasks on disconnect. Existing Windows destroy/terminate implementations do not prove held-key cleanup; investigate from observed results.
3. Test Windows elevated apps/UAC as an expected unsupported input destination. A refused SendInput call must not busy-loop; document re-enabling emulation.
4. Verify unauthorized peers are rejected in both connection directions and an authorized peer succeeds.
5. Test portal permission persistence after restart; do not infer it from a token file existing.
6. Merge prepared fixes only after their real-hardware result is recorded, as required by `AGENTS.md`.

Acceptance: ordinary desktop sharing works in both directions, recovery is demonstrably usable, no stuck input is observed in the specified failure cases, and trust checks have positive and negative results. Record recovery/response measurements without inventing thresholds or calling subjective feel a latency benchmark.

### Task 1.3: desktop platform matrix

Files: macOS backends `input-capture/src/macos.rs`, `input-emulation/src/macos.rs`, permission integration `lan-mouse-gtk/src/macos_privacy.rs`, packaging under `.github/workflows/release.yml` and `scripts/`.

1. Repeat the input/recovery suite on an actual Mac, including permissions and restart behavior.
2. Track Linux↔Windows, Linux↔macOS and Windows↔macOS, with each direction separate.
3. Track Windows↔Windows, Linux↔Linux and macOS↔macOS when two physical devices are available. No Linux VM setup is authorized by the existing project instructions.
4. Keep unavailable pairings pending. Initial Linux scope is KDE Plasma/Wayland; other Linux desktop environments need separate evidence.
5. Improve Windows packaging/UI only after the console test establishes backend behavior. No GUI redesign in the current build task.

## Phase 2: desktop text clipboard

Proposed new files, confirm boundaries before coding: `src/clipboard.rs` and an OS-adapter module per desktop platform. Existing integration points: `src/service.rs`, `src/config.rs`, `lan-mouse-ipc/src/lib.rs` and the relevant frontend controls.

1. Write a short protocol/capability proposal first. Changing the wire protocol requires explicit implementation authorization; this roadmap is not authorization to deploy such changes now.
2. Start with UTF-8 plain text, a documented byte limit, an on/off toggle and one explicitly selected peer. Defer images, rich text, clipboard history and file-list clipboard formats.
3. Prototype clipboard observation/write on each platform, including the actual KDE Wayland session. Verify the necessary platform permissions and installed dependencies before selecting a crate.
4. Write failing tests for duplicate suppression, remote-update echo prevention, invalid/oversized payload rejection, disabled sharing and peer authorization.
5. Implement the smallest message format with bounded reliable delivery, explicit origin/update identity and no clipboard content in logs.
6. Test Unicode, empty text, rapid consecutive copies, two-way copying, disconnection and toggle-off. Do not replay stale clipboard contents automatically after reconnect without an explicit policy.

Acceptance: text can be copied and pasted in both directions on tested pairs without loops, unsolicited history or unbounded memory use. Android clipboard is a separate later capability.

## Phase 3: file transfer using LocalSend components

Reference inspected during discussion: `https://github.com/localsend/localsend/tree/main/packages/core`, especially `Cargo.toml`; protocol `https://github.com/localsend/protocol`. Pin a reviewed revision during implementation because `main` can change.

### Task 3.1: core reuse feasibility gate

Proposed new file: `src/file_transfer.rs`; dependency changes in root `Cargo.toml` only after evaluation.

1. Inspect the core's current license, public API and platform requirements at a pinned revision; preserve notices for reused code.
2. Create a temporary experiment using its HTTP functionality without the Flutter app or optional WebRTC stack. Measure dependency size, idle activity and target build support instead of assuming feature flags remove every dependency.
3. Prove one authorized offer/accept/upload/cancel cycle. Determine which responsibility remains in the host application, especially file destinations and Android storage handles.
4. Design how an HTTPS transfer peer is bound to the manually trusted Hopscot identity. LocalSend discovery and a device name are not proof of authorization. Keep input and transfer certificate handling explicit.
5. Reuse the core with minimal modifications if suitable. Otherwise evaluate a minimal protocol implementation; document the trade-off before changing direction. Compatibility with standalone LocalSend remains optional.

### Task 3.2: first integrated file workflow

Files: transfer module, config/IPC definitions and existing frontends; exact frontend files depend on the UI in use at that point.

1. Start with selected files, one receiver and explicit receive approval. Defer cross-computer drag-and-drop and resumable transfers.
2. Add progress, cancel, a bounded number of concurrent transfers and a configurable/explicit destination.
3. Add tests for traversal/absolute paths, filename collisions, declared versus actual size, insufficient space, cancellation, incomplete-file cleanup and checksum mismatch. Never overwrite an existing file silently.
4. Stream to bounded buffers and temporary files; only finalize successfully verified transfers. Do not run blocking file operations on the input event loop.
5. Test large transfers while typing and moving the mouse. Separate transport tasks do not prevent network saturation; add a transfer bandwidth limit if measurements show input degradation.

Acceptance: authorized devices exchange complete files with visible errors/cancellation and no data loss in the failure suite; simultaneous input remains usable on the tested network.

## Phase 4: Android as a limited receiving device

Proposed independent companion directory: `android/`. Reuse the shared message model only where it fits. Do not port desktop GTK or pretend a touch device has the same input semantics as a desktop.

### Task 4.1: decide the supported control route

1. Confirm the user's acceptable setup: installed app + Accessibility permissions, or one-time debugging/ADB authorization. This remains unresolved and does not block desktop work.
2. Prototype taps, swipes/scrolling, dragging, editable-field text entry, rotation and return-to-desktop control on a real phone.
3. Accessibility/input-method APIs are the first candidate for an app-only experience. If they cannot produce the required pointer/keyboard behavior, evaluate an ADB-assisted route before promising seamless edge switching.
4. Explicitly test what happens when the phone locks, an app lacks accessible controls, permissions are revoked, or the companion is stopped.

### Task 4.2: integrate only the proven capabilities

1. Pair with an explicitly trusted desktop and advertise the capabilities actually implemented.
2. Start with desktop→Android control; Android→desktop physical-input forwarding is outside the first Android milestone.
3. Provide a desktop release action and an Android stop action. The desktop must not remain captured when the phone stops responding.
4. Add explicit file send/receive through Android's user-selected storage destinations after the transfer backend works there.
5. Start Android text sharing with explicit send/copy actions. Android 10+ restricts general background clipboard reads; do not promise ordinary-app automatic background sync.

Acceptance: limited features and permission requirements are visible, actual phone tests pass for advertised capabilities, unsupported operations fail clearly, and desktop input recovery works.

## Final delivery and evidence

Maintain a table of feature, OS pair, direction, build checksum, network, scenario, observed result and log location. Attach hardware results to each fix before merging it. Produce reproducible per-platform builds, source/attribution, configuration instructions and a demo script. No cloud relay, screen streaming, root requirement, UAC bypass or speculative platform support is part of the initial desktop release.
