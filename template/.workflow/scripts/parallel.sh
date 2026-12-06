#!/usr/bin/env bash
# Open Story Sessions for every ready story (herdr panes when inside herdr).
exec python3 "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/wf.py" parallel "$@"
