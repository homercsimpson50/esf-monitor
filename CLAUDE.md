# CLAUDE.md

## Project Overview

ESF Monitor — a macOS Endpoint Security Framework event viewer. Two-component architecture:

- **`server/`** — Dart CLI that spawns `eslogger` (macOS built-in, requires sudo) and streams simplified JSON events over WebSocket on `localhost:8765`
- **`app/`** — Flutter macOS desktop app that connects to the WebSocket and displays a live feed + summary dashboard

## Running

```bash
# Terminal 1 (server — requires root)
cd server && sudo dart run bin/server.dart

# Terminal 2 (Flutter app)
cd app && flutter run -d macos
```

## Architecture

```
eslogger (root) → stdout JSON → server/bin/server.dart → WebSocket :8765 → app/lib/main.dart
```

The server's `simplifyEvent()` strips raw eslogger JSON (which includes full process environments with API keys/secrets) down to: type, time, process, pid, ppid, signing_id, description, target_path.

## Key Files

- `server/bin/server.dart` — All server logic in one file. WebSocket server + eslogger process management + event simplification
- `app/lib/main.dart` — All Flutter UI in one file. EsfEvent model, WebSocket service, MonitorScreen with Live Feed and Summary tabs

## Monitored ESF Events

exec, open, write, close, fork, exit, rename, unlink, create

## Build Requirements

- macOS 13+ (for `eslogger`)
- Flutter SDK (`brew install --cask flutter`)
- Full Xcode (not just command line tools — `xcodebuild` is required)
- sudo access for the server

## Commands

```bash
# Install dependencies
cd server && dart pub get
cd app && flutter pub get

# Analyze for errors
cd app && flutter analyze

# Run tests
cd app && flutter test
```

## Security Note

Raw `eslogger` output contains full process environment variables including API keys, tokens, and credentials. The server deliberately strips this — never log or transmit raw eslogger JSON.
