# Living TTS

Living TTS is a native macOS menu-bar text-to-speech utility: a lightweight, privacy-first listening layer for your Mac.

## Run

```sh
./script/build_and_run.sh
```

The script builds the SwiftPM app, stages `dist/Living TTS.app`, signs it ad-hoc, and launches it as a menu-bar app.

## Core Controls

- Use the menu-bar item to read from the cursor, read selected text, pause/resume, stop, open the mini-player, open preferences, or quit.
- The default global hotkey is `Control + Option + R`.
- Preferences let you choose backend, English voice, speed, read mode, hotkey preset, and floating mini-player behavior.
- The mini-player floats above other windows, can be pinned, and shows current segment progress.

## Permissions

Living TTS uses local macOS APIs only by default.

- Accessibility is required for selected-text and cursor-to-end capture.
- Input Monitoring may be required for the global hotkey and clipboard-preserving copy fallback.
- Preferences include buttons that open the relevant macOS privacy panes.

## TTS Backends

- `System Voice` uses `AVSpeechSynthesizer` and English macOS voices. This is the default, offline path.
- `Voxtral Local` expects a local OpenAI-compatible speech endpoint at `http://127.0.0.1:8000/v1/audio/speech`. It is optional and never calls a cloud API from the app.

## Verification

```sh
swift test
./script/build_and_run.sh --verify
```
