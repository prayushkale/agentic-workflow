#!/usr/bin/env bash
# Story lifecycle: start | stage | set | park | merge | cleanup | list   (see wf.py)
exec python3 "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/wf.py" story "$@"
