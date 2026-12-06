#!/usr/bin/env bash
# Commit workflow/doc changes safely: pushes in docs stages, short-lived PR once main is protected.
exec python3 "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/wf.py" commit-state "$@"
