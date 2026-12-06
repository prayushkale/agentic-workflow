#!/usr/bin/env bash
# Report which credentials are configured. Prints only set / not set, never a value.
exec python3 "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/wf.py" check-env "$@"
