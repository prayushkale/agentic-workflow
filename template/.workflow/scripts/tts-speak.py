#!/usr/bin/env python3
"""Render one line of speech with Kitten TTS into a WAV file (used by .claude/hooks/notify.sh).

Run with the TTS venv's python (see tts-setup.sh), never the system python:
  <venv>/bin/python -I tts-speak.py --out /tmp/x.wav --voice Jasper --speed 1.0 --model KittenML/kitten-tts-mini-0.8 "text"
Exits non-zero on any failure so the hook can fall back to macOS `say`.
"""
import argparse
import contextlib
import io
import os
import sys

os.environ.setdefault("HF_HUB_OFFLINE", "1")  # never touch the network from a notification
os.environ.setdefault("HF_HUB_DISABLE_PROGRESS_BARS", "1")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--voice", default="Jasper")
    ap.add_argument("--speed", type=float, default=1.0)
    ap.add_argument("--model", default="KittenML/kitten-tts-mini-0.8")
    ap.add_argument("text")
    a = ap.parse_args()

    # The library prints progress chatter; keep stdout/stderr clean for the hook.
    with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
        import soundfile as sf
        from kittentts import KittenTTS

        model = KittenTTS(a.model)
        voice = a.voice if a.voice in model.available_voices else "Jasper"
        audio = model.generate(a.text, voice=voice, speed=a.speed)
        sf.write(a.out, audio, 24000)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as e:  # noqa: BLE001 - any failure means "fall back to say"
        print(f"tts-speak: {e}", file=sys.stderr)
        sys.exit(1)
