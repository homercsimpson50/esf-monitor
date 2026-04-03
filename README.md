# ESF Monitor

A macOS Endpoint Security Framework event viewer with a Flutter desktop frontend.

![macOS](https://img.shields.io/badge/platform-macOS_13%2B-blue)

## Architecture

```
┌─────────────────────────┐
│   Flutter macOS App     │
│  (live feed + summary)  │
│         ▲               │
│         │ WebSocket     │
│         ▼               │
│   Dart server (root)    │
│   eslogger → JSON → WS │
└─────────────────────────┘
```

- **Server**: Runs `eslogger` (macOS built-in) with sudo, parses ESF events, streams them over a local WebSocket on port 8765
- **App**: Flutter macOS desktop app that connects to the WebSocket and displays a live event feed with summary dashboard

## Requirements

- macOS 13+ (for `eslogger`)
- Flutter SDK
- sudo access (eslogger requires root)

## Setup

```bash
# Install dependencies
cd server && dart pub get
cd ../app && flutter pub get
```

## Usage

**Terminal 1** — start the server (requires sudo):
```bash
cd server
sudo dart run bin/server.dart
```

**Terminal 2** — start the Flutter app:
```bash
cd app
flutter run -d macos
```

## Monitored Events

exec, open, write, close, fork, exit, rename, unlink, create

## Features

- **Live Feed**: Real-time scrolling event log with color-coded event types
- **Summary**: Event type breakdown and top processes by activity count
- Pause/resume, auto-scroll, clear controls
- Auto-reconnect to server
