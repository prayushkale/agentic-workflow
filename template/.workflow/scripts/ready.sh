#!/usr/bin/env bash
# List stories that can start now, and why the others must wait.
exec python3 "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/wf.py" ready "$@"
