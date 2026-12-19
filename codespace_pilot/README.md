# Codespace Pilot (Flutter + Termux)

A pretty, plain-text Flutter Android terminal designed specifically for **GitHub Codespaces** and **AI CLI coding agents** (**Codex**, **Claude Code**, and **Gemini Antigravity**), backed by **Termux**.

## Progressive Flow

1. **Termux Backend** — Connects over loopback WebSocket (`ws://127.0.0.1:8765`) to the bundled zero-dependency Python PTY bridge (`termux_bridge/bridge.py`). Also wires Android's official `com.termux.RUN_COMMAND` intent (`MainActivity.kt`) so you can launch Termux directly from the app. Includes a **Try Demo** mode to preview the full UI immediately.
2. **Codespace Picker & SSH** — Lists your Codespaces via `gh codespace list --json ...`, lets you filter by repo/name, and progressively opens an SSH PTY session (`gh codespace ssh -c <name>`).
3. **Agent Installer + Plain-Text Stream** — One-tap chips to install or launch:
   - **Codex CLI** (`npm install -g @openai/codex` → `codex`)
   - **Claude Code** (`curl -fsSL https://claude.ai/install.sh | bash` → `claude`)
   - **Gemini Antigravity** (`curl -fsSL https://antigravity.google/cli/install.sh | bash` → `agy`)
   
   ANSI escape codes and spinner redraws are stripped by default so output reads as calm, copyable plain text while you keep sending follow-up instructions from a thumb-friendly composer.

## Structure

- `lib/main.dart` — App shell and 3-step progressive rail
- `lib/screens/connect_screen.dart` — Step 1: Termux pairing, setup snippet, demo launch
- `lib/screens/codespaces_screen.dart` — Step 2: Environment pills, search, Codespace cards
- `lib/screens/workspace_screen.dart` — Step 3: Agent installer/launcher chips, plain-text stream, prompt bar
- `lib/state/pilot_controller.dart` — Central `ChangeNotifier` state coordinator
- `lib/services/bridge_client.dart` — Bidirectional WebSocket PTY client
- `lib/services/termux_intent_service.dart` — Android `RUN_COMMAND` MethodChannel wrapper
- `lib/services/ansi_cleaner.dart` — ANSI/OSC/carriage-return stripper for plain-text output
- `lib/services/demo_backend.dart` — Built-in interactive demo simulator
- `android/.../MainActivity.kt` & `AndroidManifest.xml` — Native Termux intent integration
- `termux_bridge/bridge.py` — Zero-dependency Python 3 WebSocket + PTY bridge for Termux

## Termux Setup

```bash
pkg install -y python openssh gh
gh auth login
mkdir -p ~/codespace_pilot
# Copy termux_bridge/bridge.py to ~/codespace_pilot/bridge.py
python3 ~/codespace_pilot/bridge.py
```

Optional token protection:

```bash
python3 ~/codespace_pilot/bridge.py --token "your-secret-token"
```

To allow the **Start in Termux** button to trigger `com.termux.RUN_COMMAND`:

```bash
echo "allow-external-apps=true" >> ~/.termux/termux.properties
termux-reload-settings
```

## Build & Run (Flutter)

```bash
cd codespace_pilot
flutter pub get
flutter analyze
flutter test
flutter run
```

To build a release APK or web bundle:

```bash
flutter build apk --release   # outputs build/app/outputs/flutter-apk/app-release.apk
flutter build web --release   # outputs build/web/
```

> Verified with Flutter 3.50.3 (Dart 3.14.3): `flutter test` passes (6/6), and both release APK and web builds succeed. `flutter analyze` reports no errors or warnings (only deprecation info notices for `package:flutter/material.dart` after Flutter 3.47).
