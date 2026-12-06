#!/usr/bin/env bash
# Workflow status line:  04a · ENG-12 · ▶ localhost:5174 · opus · ctx 23% · 5h 41% · wk 12% · $1.82
# Reads Claude Code's status JSON on stdin. Also snapshots usage to .workflow/.usage.json so /advance
# can log per-stage usage in AI_USAGE.md. Must stay fast: no network, no git fetch.
INPUT="$(cat)"
exec python3 - "$INPUT" <<'PYEOF'
import json, os, re, subprocess, sys

try:
    d = json.loads(sys.argv[1] or "{}")
except Exception:
    d = {}

cwd = (d.get("workspace") or {}).get("current_dir") or d.get("cwd") or os.getcwd()

def git(*args):
    try:
        return subprocess.check_output(["git", "-C", cwd] + list(args), stderr=subprocess.DEVNULL, text=True).strip()
    except Exception:
        return ""

def rj(path):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return {}

root = git("rev-parse", "--show-toplevel") or cwd
common = git("rev-parse", "--path-format=absolute", "--git-common-dir")
branch = git("rev-parse", "--abbrev-ref", "HEAD")
m = re.match(r"^(?:feat|fix|chore)/([A-Za-z]+-\d+)", branch or "")
ticket = m.group(1).upper() if m else ""

state = rj(os.path.join(root, ".workflow", "state.json"))
parts = []

def stage_code(s):
    return (s or "").split("-")[0]

if ticket:
    story = rj(os.path.join(root, ".workflow", "stories", f"{ticket}.json"))
    parts.append(stage_code(story.get("stage")) or stage_code(state.get("current_stage")))
    parts.append(ticket)
elif state:
    parts.append(stage_code(state.get("current_stage")) or "?")
    if state.get("active_ticket"):
        parts.append(state["active_ticket"])

def link(url, text):
    return f"\x1b]8;;{url}\x1b\\{text}\x1b]8;;\x1b\\"

preview = rj(os.path.join(root, ".workflow", "preview.json"))
if preview.get("url"):
    shown = re.sub(r"^https?://", "", preview["url"])
    label = f"{preview['label']} " if preview.get("label") and not preview["url"].startswith("http://localhost") else ""
    parts.append("▶ " + label + link(preview["url"], shown))
elif common:
    reg = rj(os.path.join(common, "workflow-locks", "registry.json")).get("stories", {})
    running = sorted((t, v.get("port")) for t, v in reg.items() if v.get("status") == "running" and v.get("port"))
    if running:
        parts.append("▶ " + " ".join(link(f"http://localhost:{p}", f"{t}:{p}") for t, p in running))

model = ((d.get("model") or {}).get("display_name") or "").split(" ")[0].lower()
if model:
    parts.append(model)
ctx = (d.get("context_window") or {}).get("used_percentage")
if ctx is not None:
    parts.append(f"ctx {round(ctx)}%")
rl = d.get("rate_limits") or {}
if (rl.get("five_hour") or {}).get("used_percentage") is not None:
    parts.append(f"5h {round(rl['five_hour']['used_percentage'])}%")
if (rl.get("seven_day") or {}).get("used_percentage") is not None:
    parts.append(f"wk {round(rl['seven_day']['used_percentage'])}%")
cost = (d.get("cost") or {}).get("total_cost_usd")
if cost is not None:
    parts.append(f"${cost:.2f}")
if common and os.path.exists(os.path.join(common, "workflow-locks", "autopilot-active")):
    parts.append("\U0001F319 autopilot")

print(" · ".join(p for p in parts if p))

# Usage snapshot for /advance (gitignored).
try:
    snap = {"model": (d.get("model") or {}).get("display_name"), "context_pct": ctx, "cost_usd": cost,
            "five_hour_pct": (rl.get("five_hour") or {}).get("used_percentage"),
            "seven_day_pct": (rl.get("seven_day") or {}).get("used_percentage"),
            "session_id": d.get("session_id"), "lines_added": (d.get("cost") or {}).get("total_lines_added"),
            "lines_removed": (d.get("cost") or {}).get("total_lines_removed")}
    os.makedirs(os.path.join(root, ".workflow"), exist_ok=True)
    with open(os.path.join(root, ".workflow", ".usage.json"), "w", encoding="utf-8") as f:
        json.dump(snap, f)
except Exception:
    pass
PYEOF
