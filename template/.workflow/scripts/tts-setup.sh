#!/usr/bin/env bash
# One-time, per-Mac setup of a natural local voice (Kitten TTS) for the notification hook.
#
# Usage:
#   .workflow/scripts/tts-setup.sh            install (or repair) and play a test line
#   .workflow/scripts/tts-setup.sh --voices   play every voice so you can pick one
#   .workflow/scripts/tts-setup.sh --remove   delete the install (the hook falls back to macOS `say`)
#
# Installs into ${WORKFLOW_TTS_HOME:-~/.local/share/agentic-workflow/tts}, shared by every project.
# About 290 MB on disk plus the model (80 MB). torch is NOT installed: Kitten pulls it in only via
# misaki[en] -> spacy-curated-transformers, which English synthesis does not use.
# After setup, notify.sh speaks with Kitten automatically; WORKFLOW_TTS=say switches back.

set -eo pipefail

TTS_HOME="${WORKFLOW_TTS_HOME:-$HOME/.local/share/agentic-workflow/tts}"
VENV="$TTS_HOME/venv"
PY="$VENV/bin/python"
MODEL="${WORKFLOW_TTS_MODEL:-KittenML/kitten-tts-mini-0.8}"
KITTEN_WHEEL="https://github.com/KittenML/KittenTTS/releases/download/0.8.1/kittentts-0.8.1-py3-none-any.whl"
SPEAK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/tts-speak.py"
VOICES="Jasper Bella Luna Bruno Rosie Hugo Kiki Leo"

play_line() {  # play_line <voice> <text>
  local dir
  dir="$(mktemp -d)"
  "$PY" -I "$SPEAK" --out "$dir/line.wav" --voice "$1" --model "$MODEL" "$2"
  afplay "$dir/line.wav" 2>/dev/null || echo "  (no afplay here to play it)"
  rm -rf "$dir"
}

case "${1:-}" in
  --remove)
    rm -rf "$TTS_HOME"
    echo "Removed $TTS_HOME. Notifications use macOS \`say\` again."
    exit 0 ;;
  --voices)
    [[ -x "$PY" ]] || { echo "Not installed yet: run $0 first." >&2; exit 1; }
    for v in $VOICES; do
      echo "  $v"
      play_line "$v" "Hi, I'm $v. Your project needs your permission to run Bash."
    done
    echo "Pick one: add  export WORKFLOW_TTS_VOICE=<Name>  to ~/.zshrc, then open a new terminal."
    exit 0 ;;
  "") ;;
  *) sed -n 2,12p "$0"; exit 1 ;;
esac

echo "Installing Kitten TTS into $TTS_HOME"
mkdir -p "$TTS_HOME"
if command -v uv >/dev/null 2>&1; then
  # onnxruntime wheels lag new Python releases, so pin a well-supported one.
  [[ -x "$PY" ]] || uv venv -q --python 3.12 "$VENV"
  PIP="uv pip install -q --python $PY"
else
  [[ -x "$PY" ]] || python3 -m venv "$VENV"
  "$PY" -m pip install -q --upgrade pip
  PIP="$PY -m pip install -q"
fi
$PIP --no-deps "$KITTEN_WHEEL"
$PIP num2words spacy espeakng_loader "misaki>=0.9.4" phonemizer-fork onnxruntime soundfile numpy huggingface_hub

echo "Downloading the voice model ($MODEL, about 80 MB)"
HF_HUB_OFFLINE=0 "$PY" -I -c 'import sys; from huggingface_hub import snapshot_download; snapshot_download(sys.argv[1])' "$MODEL" >/dev/null

echo "Test: you should hear a natural voice now."
play_line "${WORKFLOW_TTS_VOICE:-Jasper}" "Kitten voice is ready. Notifications will sound like this."
echo "Done. Hear all voices: $0 --voices"
