#!/usr/bin/env bash
set -euo pipefail

PORT="${PORT:-4173}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PREVIEW_DIR="$ROOT_DIR/web-preview"

cd "$PREVIEW_DIR"

echo "Living TTS preview: http://127.0.0.1:$PORT"
python3 -m http.server "$PORT" --bind 127.0.0.1
