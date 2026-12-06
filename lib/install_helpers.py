#!/usr/bin/env python3
"""Merge/migration helpers for install.sh (fresh install and --upgrade). Python 3.9 compatible.

Every helper is idempotent: running it twice leaves the same result.
"""
import json
import os
import re
import shutil
import sys

BEGIN = "<!-- WORKFLOW-KIT:BEGIN"
END = "<!-- WORKFLOW-KIT:END -->"
KIT_HOOK_RE = re.compile(r"\.claude/hooks/(stage-gate|notify|session-banner|autopilot-gate)\.sh")


def load(path, default=None):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except FileNotFoundError:
        return default


def dump(path, data):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
        f.write("\n")


def backup(path):
    if os.path.exists(path):
        shutil.copy2(path, path + ".pre-upgrade.bak")


def fill_missing(dst, src):
    """Add keys from src that dst lacks (recursively for dicts). Never overwrites existing values."""
    for k, v in src.items():
        if k not in dst:
            dst[k] = v
        elif isinstance(v, dict) and isinstance(dst[k], dict):
            fill_missing(dst[k], v)
    return dst


def migrate_state(dst_path, src_path, project_name, mode):
    src = load(src_path)
    dst = load(dst_path)
    if dst is None:
        src["project_name"] = project_name
        src["project_mode"] = mode
        dump(dst_path, src)
        return "created"
    before = json.dumps(dst, sort_keys=True)
    fill_missing(dst, src)
    paths = list(dst.get("allowed_write_paths") or [])
    for p in src.get("allowed_write_paths", []):
        if p not in paths:
            paths.append(p)
    dst["allowed_write_paths"] = paths
    dst["schema_version"] = max(int(dst.get("schema_version", 1)), int(src.get("schema_version", 1)))
    if json.dumps(dst, sort_keys=True) == before:
        return "unchanged"
    backup(dst_path)
    dump(dst_path, dst)
    return "migrated"


def merge_models(dst_path, src_path):
    """Kit owns stage definitions; the project keeps its own `workflow` tuning (e.g. max_parallel_stories)."""
    src = load(src_path)
    dst = load(dst_path) or {}
    user_wf = dst.get("workflow", {})
    src.setdefault("workflow", {}).update({k: v for k, v in user_wf.items() if k in src["workflow"]})
    dump(dst_path, src)


def merge_settings(dst_path, src_path):
    src = load(src_path)
    dst = load(dst_path)
    if dst is None:
        dump(dst_path, src)
        return "created"
    backup(dst_path)
    # Hooks: drop every entry that runs a kit hook (any kit version), then add the current kit entries.
    hooks = dst.setdefault("hooks", {})
    for event in list(hooks):
        kept = []
        for entry in hooks[event]:
            inner = [h for h in entry.get("hooks", []) if not KIT_HOOK_RE.search(h.get("command", ""))]
            if inner:
                kept.append(dict(entry, hooks=inner))
        if kept:
            hooks[event] = kept
        else:
            del hooks[event]
    for event, entries in src.get("hooks", {}).items():
        hooks.setdefault(event, []).extend(entries)
    # Status line: install the kit's unless the project has its own.
    cur = dst.get("statusLine")
    if not cur or "statusline.sh" in (cur.get("command") or ""):
        dst["statusLine"] = src["statusLine"]
    # Env: add kit defaults without overriding project values.
    env = dst.setdefault("env", {})
    for k, v in src.get("env", {}).items():
        env.setdefault(k, v)
    dump(dst_path, dst)
    return "merged"


def kit_block(template_text):
    start = template_text.index(BEGIN)
    end = template_text.index(END) + len(END)
    return template_text[start:end]


def merge_claude_md(dst_path, src_path):
    tpl = open(src_path, encoding="utf-8").read()
    block = kit_block(tpl)
    project_tail = tpl[tpl.index(END) + len(END):]
    if not os.path.exists(dst_path):
        open(dst_path, "w", encoding="utf-8").write(tpl)
        return "created"
    cur = open(dst_path, encoding="utf-8").read()
    if BEGIN in cur and END in cur:
        new = cur[:cur.index(BEGIN)] + block + cur[cur.index(END) + len(END):]
        result = "updated kit block"
    elif "Smart Staggered Workflow" in cur or "Smart Workflow Guide" in cur:
        # Kit v1 (no markers): everything before "## 7. Project Tech Commands" was kit text.
        m = re.search(r"^## 7\. Project Tech Commands[^\n]*\n", cur, flags=re.M)
        if m:
            rest = "## 8. Project Tech Commands & Rules (Populated in Stage 6 / Story 0; never overwritten by upgrades)\n" + cur[m.end():]
        else:
            rest = project_tail.lstrip("\n")
        rest = rest.replace("## 7. Existing Project Rules (Preserved Automatically)",
                            "## 9. Existing Project Rules (Preserved Automatically)")
        new = block + "\n\n" + rest
        result = "migrated v1 CLAUDE.md to marked kit block"
    else:
        # A project CLAUDE.md that never had the kit: kit block first, project rules preserved below.
        new = block + "\n" + project_tail.rstrip("\n") + "\n\n## 9. Existing Project Rules (Preserved Automatically)\n\n" + cur
        result = "merged kit block into existing CLAUDE.md"
    if new != cur:
        backup(dst_path)
        open(dst_path, "w", encoding="utf-8").write(new)
        return result
    return "unchanged"


def ensure_usage_section(dst_path, src_path):
    tpl = open(src_path, encoding="utf-8").read()
    if not os.path.exists(dst_path):
        open(dst_path, "w", encoding="utf-8").write(tpl)
        return "created"
    cur = open(dst_path, encoding="utf-8").read()
    if "## Usage per Stage / Story" in cur:
        return "unchanged"
    section = tpl[tpl.index("## Usage per Stage / Story"):]
    open(dst_path, "a", encoding="utf-8").write("\n" + section)
    return "added usage table"


def ensure_lines(path, lines):
    existing = open(path, encoding="utf-8").read().splitlines() if os.path.exists(path) else []
    added = [l for l in lines if l not in existing]
    if added:
        with open(path, "a", encoding="utf-8") as f:
            if existing and existing[-1].strip():
                f.write("\n")
            f.write("\n".join(added) + "\n")
    return added


def prune_manifest(target, old_manifest, new_files):
    """Remove kit files that a previous kit version installed but this version no longer ships."""
    if not os.path.exists(old_manifest):
        return []
    removed = []
    for rel in open(old_manifest, encoding="utf-8").read().split():
        if rel not in new_files and os.path.isfile(os.path.join(target, rel)):
            os.remove(os.path.join(target, rel))
            removed.append(rel)
    return removed


if __name__ == "__main__":
    cmd, args = sys.argv[1], sys.argv[2:]
    if cmd == "state":
        print(migrate_state(*args))
    elif cmd == "models":
        merge_models(*args)
    elif cmd == "settings":
        print(merge_settings(*args))
    elif cmd == "claude-md":
        print(merge_claude_md(*args))
    elif cmd == "ai-usage":
        print(ensure_usage_section(*args))
    elif cmd == "lines":
        added = ensure_lines(args[0], args[1:])
        print(f"added {len(added)}")
    elif cmd == "prune":
        target, old_manifest, new_list = args
        new_files = set(open(new_list, encoding="utf-8").read().split())
        for r in prune_manifest(target, old_manifest, new_files):
            print(f"removed obsolete kit file {r}")
    else:
        raise SystemExit(f"unknown helper command {cmd}")
