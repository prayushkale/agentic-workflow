#!/usr/bin/env python3
"""Readable live view of `claude -p --output-format stream-json --verbose` for autopilot panes.

Shows Claude's text, one line per tool call, rate-limit waits and the final result. Reads stdin.
"""
import json
import sys

DIM, BOLD, CYAN, YEL, RED, GRN, RST = "\033[2m", "\033[1m", "\033[36m", "\033[33m", "\033[31m", "\033[32m", "\033[0m"


def short(v, n=110):
    s = " ".join(str(v).split())
    return s if len(s) <= n else s[: n - 1] + "…"


def tool_line(block):
    name = block.get("name", "?")
    inp = block.get("input") or {}
    detail = (inp.get("command") or inp.get("file_path") or inp.get("pattern") or inp.get("description")
              or inp.get("skill") or inp.get("url") or "")
    return f"{CYAN}⚙ {name}{RST} {DIM}{short(detail)}{RST}"


for raw in sys.stdin:
    raw = raw.strip()
    if not raw:
        continue
    try:
        e = json.loads(raw)
    except Exception:
        print(DIM + short(raw, 200) + RST, flush=True)
        continue
    t = e.get("type")
    if t == "assistant":
        for b in (e.get("message") or {}).get("content") or []:
            if b.get("type") == "text" and b.get("text", "").strip():
                print(b["text"].strip(), flush=True)
            elif b.get("type") == "tool_use":
                print(tool_line(b), flush=True)
    elif t == "system" and e.get("subtype") == "api_retry":
        print(f"{YEL}⏳ API retry {e.get('attempt')} in {int(e.get('retry_delay_ms', 0)) // 1000}s "
              f"({e.get('error', '')}){RST}", flush=True)
    elif t == "rate_limit_event":
        info = e.get("rate_limit_info") or {}
        if info.get("status") in ("rejected", "allowed_warning"):
            print(f"{YEL}⚠ usage limit {info.get('status')} (resets at {info.get('resetsAt')}){RST}", flush=True)
    elif t == "result":
        ok = not e.get("is_error")
        color = GRN if ok else RED
        cost = e.get("total_cost_usd")
        cost_txt = (" · $%.2f" % cost) if isinstance(cost, (int, float)) else ""
        print(f"{color}{BOLD}■ result: {e.get('subtype')} · turns {e.get('num_turns')}{cost_txt}{RST}",
              flush=True)
