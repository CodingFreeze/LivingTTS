# Living TTS

Living TTS is a native macOS menu-bar text-to-speech utility: a lightweight, privacy-first listening layer for your Mac.

## Run

```sh
./script/build_and_run.sh
```

The script builds the SwiftPM app, stages `dist/Living TTS.app`, signs it with the local Apple Development identity when available, and launches it as a menu-bar app.
The browser preview is optional and is only for mock UI inspection.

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
- `Voxtral Local` uses a local OpenAI-compatible speech endpoint at `http://127.0.0.1:8000/v1/audio/speech`. If `~/voxtral-local/.venv/bin/mlx_audio.server` is installed, the app will start it automatically when needed. You do not need the browser preview server to use the native app.
- `Qwen Local` uses Qwen3-TTS through a local MLX-Audio OpenAI-compatible speech endpoint at `http://127.0.0.1:8091/v1/audio/speech`. The default model is `mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-4bit`; set `LIVING_TTS_QWEN_MODEL` to override it. If `~/qwen-tts-local/.venv/bin/python3` has `mlx-audio` installed, the app starts the server automatically when needed.

## Optional Qwen Local Setup

Qwen Local is wired into the app, but it needs MLX-Audio available locally:

```sh
mkdir -p ~/qwen-tts-local
cd ~/qwen-tts-local
python3 -m venv .venv
source .venv/bin/activate
pip install -U mlx-audio
pip install -U uvicorn fastapi pydantic webrtcvad python-multipart
pip install 'setuptools<81'
```

You can verify the server manually:

```sh
~/qwen-tts-local/.venv/bin/python3 -m mlx_audio.server --host 127.0.0.1 --port 8091
```

## Verification

```sh
swift test
./script/build_and_run.sh --verify
```
