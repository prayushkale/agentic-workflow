#!/usr/bin/env python3
"""Workflow kit helper: stories, waves, parallel Story Sessions, merge lock, state commits, autopilot support.

Python 3.9 compatible (macOS system python). Called through thin wrappers in .workflow/scripts/*.sh.

Concepts (see the kit's GLOSSARY.md):
  backlog   .workflow/backlog.json (committed in Stage 5): stories with depends_on / touches / ui / wave
  story     .workflow/stories/<TICKET>.json (committed on the story branch): per-story progress
  registry  <git-common-dir>/workflow-locks/registry.json (local only): which stories run / are parked, slots, ports
  worktree  <main>/.claude/worktrees/<TICKET> on branch feat/<ticket>-<slug> (fix/ for bugs)
"""
import argparse
import datetime
import fnmatch
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import time

STAGE_FLOW = ["07-implement-story", "08-verify-and-browser", "09-review-and-security", "10-commit-pr-merge"]
UNION_FILES = ["AI_USAGE.md", "docs/ASSUMPTIONS.md", ".workflow/friction.log"]
STORY_DONE = ("done",)


# ----------------------------------------------------------------------------- helpers
def run(cmd, cwd=None, check=True, capture=True):
    res = subprocess.run(cmd, cwd=cwd, text=True,
                         stdout=subprocess.PIPE if capture else None,
                         stderr=subprocess.PIPE if capture else None)
    if check and res.returncode != 0:
        msg = (res.stderr or res.stdout or "").strip()
        raise SystemExit(f"ERROR: {' '.join(cmd)}\n{msg}")
    return res


def git(args, cwd=None, check=True):
    return run(["git"] + args, cwd=cwd, check=check)


def out(args, cwd=None):
    res = git(args, cwd=cwd, check=False)
    return res.stdout.strip() if res.returncode == 0 else ""


def now_iso():
    return datetime.datetime.now().isoformat(timespec="seconds")


def die(msg, code=1):
    print(msg, file=sys.stderr)
    sys.exit(code)


def read_json(path, default=None):
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return default


def write_json(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    os.replace(tmp, path)


class Repo:
    """Resolves the main checkout and the current checkout (which may be a story worktree)."""

    def __init__(self):
        self.root = out(["rev-parse", "--show-toplevel"]) or os.getcwd()
        common = out(["rev-parse", "--path-format=absolute", "--git-common-dir"]) or os.path.join(self.root, ".git")
        self.git_common = common
        self.main_root = os.path.dirname(common) if os.path.basename(common) == ".git" else self.root
        self.locks = os.path.join(common, "workflow-locks")
        os.makedirs(self.locks, exist_ok=True)
        self.registry_path = os.path.join(self.locks, "registry.json")

    # --- config
    @property
    def models(self):
        return read_json(os.path.join(self.main_root, ".workflow", "models.json"), {}) or {}

    @property
    def settings(self):
        s = {"max_parallel_stories": 3, "preview_base_port": 5173, "merge_timeout_minutes": 45,
             "merge_lock_stale_minutes": 90, "max_fix_attempts": 3}
        s.update(self.models.get("workflow", {}))
        return s

    def state(self, root=None):
        return read_json(os.path.join(root or self.root, ".workflow", "state.json"), {}) or {}

    def backlog(self):
        return read_json(os.path.join(self.main_root, ".workflow", "backlog.json"), {"stories": []}) or {"stories": []}

    def branch(self, root=None):
        return out(["rev-parse", "--abbrev-ref", "HEAD"], cwd=root or self.root)

    def has_remote(self):
        return bool(out(["remote", "get-url", "origin"], cwd=self.main_root))

    # --- registry (local runtime state shared by all worktrees)
    def registry(self):
        return read_json(self.registry_path, {"stories": {}}) or {"stories": {}}

    def save_registry(self, reg):
        write_json(self.registry_path, reg)

    def worktree_path(self, ticket):
        return os.path.join(self.main_root, ".claude", "worktrees", ticket)

    def story_file(self, ticket, root=None):
        return os.path.join(root or self.worktree_path(ticket), ".workflow", "stories", f"{ticket}.json")

    def current_ticket(self):
        return ticket_from_branch(self.branch())


def ticket_from_branch(branch):
    m = re.match(r"^(?:feat|fix|chore)/([A-Za-z]+-\d+)", branch or "")
    return m.group(1).upper() if m else ""


class Lock:
    """Directory lock in the git common dir, so every worktree and lane sees the same lock."""

    def __init__(self, repo, name, owner, stale_minutes=90):
        self.path = os.path.join(repo.locks, name + ".lock")
        self.owner = owner
        self.stale = stale_minutes * 60

    def _info(self):
        return read_json(os.path.join(self.path, "owner.json"), {}) or {}

    def acquire(self, wait_seconds=3600, quiet=False):
        start = time.time()
        announced = False
        while True:
            try:
                os.mkdir(self.path)
                write_json(os.path.join(self.path, "owner.json"),
                           {"owner": self.owner, "pid": os.getpid(), "since": time.time()})
                return True
            except FileExistsError:
                info = self._info()
                if info.get("owner") == self.owner:
                    return True
                age = time.time() - float(info.get("since", time.time()))
                if age > self.stale:
                    print(f"Removing stale lock {self.path} held by {info.get('owner')} for {int(age/60)} min")
                    shutil.rmtree(self.path, ignore_errors=True)
                    continue
                if time.time() - start > wait_seconds:
                    return False
                if not announced and not quiet:
                    print(f"Waiting for lock '{os.path.basename(self.path)}' held by {info.get('owner')} ...")
                    announced = True
                time.sleep(5)

    def release(self):
        if self._info().get("owner") == self.owner:
            shutil.rmtree(self.path, ignore_errors=True)


# ----------------------------------------------------------------------------- story status
def origin_story_status(repo, ticket):
    """Status of a story as recorded on origin/main (merged stories carry status 'done')."""
    for ref in ("origin/main", "main", "origin/master", "master"):
        raw = out(["show", f"{ref}:.workflow/stories/{ticket}.json"], cwd=repo.main_root)
        if raw:
            try:
                return json.loads(raw).get("status", "")
            except Exception:
                return ""
    return ""


def story_states(repo, fetch=True):
    """Merge backlog + origin/main story files + local registry into one view."""
    if fetch and repo.has_remote():
        git(["fetch", "-q", "origin"], cwd=repo.main_root, check=False)
    reg = repo.registry()["stories"]
    rows = []
    for s in repo.backlog().get("stories", []):
        t = s["ticket"].upper()
        st = origin_story_status(repo, t)
        r = reg.get(t, {})
        if st in STORY_DONE:
            status = "done"
        elif r.get("status") in ("running", "parked"):
            status = r["status"]
        else:
            status = "todo"
        # A story file inside an existing worktree is the freshest local truth.
        local = read_json(repo.story_file(t), {}) if os.path.isdir(repo.worktree_path(t)) else {}
        rows.append(dict(s, ticket=t, status=status, stage=local.get("stage", ""), port=r.get("port"),
                         slot=r.get("slot"), lane=r.get("lane"), parked_reason=r.get("parked_reason", "")))
    return rows


def glob_prefix(g):
    return re.split(r"[*?\[]", g, maxsplit=1)[0].rstrip("/")


def touches_overlap(a, b):
    for x in a or []:
        for y in b or []:
            px, py = glob_prefix(x), glob_prefix(y)
            if not px or not py or px == py or px.startswith(py + "/") or py.startswith(px + "/"):
                return True
    return False


def compute_waves(stories):
    """Layer stories: a story's wave is after all its deps; stories sharing a hotspot never share a wave."""
    by_t = {s["ticket"].upper(): s for s in stories}
    wave_of = {}
    remaining = list(by_t)
    w = 0
    while remaining:
        w += 1
        placed = []
        for t in list(remaining):
            deps = [d.upper() for d in by_t[t].get("depends_on", [])]
            if any(d in by_t and wave_of.get(d, 10 ** 9) >= w for d in deps):
                continue
            if any(touches_overlap(by_t[t].get("touches"), by_t[p].get("touches")) for p in placed):
                continue
            placed.append(t)
        if not placed:  # dependency cycle or unknown: place the rest sequentially
            placed = [remaining[0]]
        for t in placed:
            wave_of[t] = w
            remaining.remove(t)
    return wave_of


def ready_stories(repo, rows=None):
    rows = rows if rows is not None else story_states(repo)
    status = {r["ticket"]: r["status"] for r in rows}
    running = [r for r in rows if r["status"] == "running"]
    waves = compute_waves(rows)
    ready, waiting = [], []
    for r in sorted(rows, key=lambda r: (waves.get(r["ticket"], 99), rows.index(r))):
        if r["status"] != "todo":
            continue
        deps = [d.upper() for d in r.get("depends_on", [])]
        unmet = [d for d in deps if status.get(d, "done") != "done"]
        clash = [x["ticket"] for x in running + ready if touches_overlap(r.get("touches"), x.get("touches"))]
        if unmet or clash:
            waiting.append((r["ticket"], unmet, clash))
        else:
            ready.append(r)
    return ready, waiting


# ----------------------------------------------------------------------------- commands: story
def slugify(text):
    s = re.sub(r"[^a-z0-9]+", "-", (text or "").lower()).strip("-")
    return s[:40] or "story"


def cmd_story_start(repo, a):
    t = a.ticket.upper()
    wt = repo.worktree_path(t)
    reg = repo.registry()
    meta = next((s for s in repo.backlog().get("stories", []) if s["ticket"].upper() == t), {})
    title = a.title or meta.get("title", t)
    slug = a.slug or meta.get("slug") or slugify(title)
    kind = "fix" if a.fix else ("chore" if a.chore else "feat")
    branch = f"{kind}/{t.lower()}-{slug}"

    if os.path.isdir(wt):
        print(f"Worktree already exists: {wt}")
    else:
        base = "main"
        if repo.has_remote():
            git(["fetch", "-q", "origin"], cwd=repo.main_root, check=False)
            if out(["rev-parse", "--verify", "-q", "origin/main"], cwd=repo.main_root):
                base = "origin/main"
        exists = out(["rev-parse", "--verify", "-q", branch], cwd=repo.main_root)
        os.makedirs(os.path.dirname(wt), exist_ok=True)
        if exists:
            git(["worktree", "add", wt, branch], cwd=repo.main_root)
        else:
            git(["worktree", "add", "-b", branch, wt, base], cwd=repo.main_root)
        # gitignored local env files the app needs (like .worktreeinclude)
        for name in (".env", ".env.local", ".dev.vars"):
            src = os.path.join(repo.main_root, name)
            if os.path.isfile(src):
                shutil.copy2(src, os.path.join(wt, name))

    used = {v.get("slot") for k, v in reg["stories"].items() if v.get("status") == "running" and k != t}
    slot = reg["stories"].get(t, {}).get("slot") or next(i for i in range(1, 100) if i not in used)
    port = int(repo.settings["preview_base_port"]) + slot - 1

    sf = repo.story_file(t, wt)
    story = read_json(sf, {}) or {}
    if a.fix:
        first_stage = "bug-fix"
    elif repo.state(repo.main_root).get("current_stage") == "06-story-0-foundation":
        first_stage = "06-story-0-foundation"
    else:
        first_stage = STAGE_FLOW[0]
    story.update({
        "ticket": t, "title": title, "branch": branch,
        "stage": story.get("stage") or first_stage,
        "status": "in_progress", "port": port,
        "depends_on": meta.get("depends_on", []), "touches": meta.get("touches", []), "ui": meta.get("ui", True),
        "attempts": story.get("attempts", 0), "started": story.get("started") or now_iso(),
    })
    story.setdefault("history", []).append({"at": now_iso(), "event": "start"})
    write_json(sf, story)
    write_json(os.path.join(wt, ".workflow", "preview.json"),
               {"label": t, "url": f"http://localhost:{port}", "port": port})

    reg["stories"][t] = dict(reg["stories"].get(t, {}), status="running", slot=slot, port=port, worktree=wt,
                             branch=branch, lane=a.lane or reg["stories"].get(t, {}).get("lane"), updated=now_iso())
    repo.save_registry(reg)

    git(["add", sf], cwd=wt)
    if out(["diff", "--cached", "--name-only"], cwd=wt):
        git(["-c", "core.hooksPath=/dev/null", "commit", "-q", "-m", f"chore({t}): start story"], cwd=wt)
    print(json.dumps({"ticket": t, "worktree": wt, "branch": branch, "port": port, "slot": slot}))


def load_current_story(repo):
    t = repo.current_ticket()
    if not t:
        die("Not on a story branch (feat|fix|chore/<TICKET>-slug). Run this inside the story's worktree.")
    sf = repo.story_file(t, repo.root)
    story = read_json(sf)
    if story is None:
        die(f"No story file at {sf}. Start the story with `.workflow/scripts/story.sh start {t}`.")
    return t, sf, story


def cmd_story_stage(repo, a):
    t, sf, story = load_current_story(repo)
    cur = story.get("stage", STAGE_FLOW[0])
    if a.target and a.target != "next":
        nxt = a.target
    else:
        nxt = STAGE_FLOW[STAGE_FLOW.index(cur) + 1] if cur in STAGE_FLOW and cur != STAGE_FLOW[-1] else cur
    story["stage"] = nxt
    story.setdefault("history", []).append({"at": now_iso(), "event": f"stage {cur} -> {nxt}"})
    write_json(sf, story)
    meta = repo.models.get("stages", {}).get(nxt, {})
    print(f"STORY {t}: {cur} -> {nxt} ({meta.get('name', nxt)})")
    if meta:
        print(f"RECOMMENDED MODEL: /model {meta.get('model')} (effort: {meta.get('effort')})")


def cmd_story_set(repo, a):
    t, sf, story = load_current_story(repo)
    if a.field == "attempts+1":
        story["attempts"] = int(story.get("attempts", 0)) + 1
        print(f"{t}: fix attempt {story['attempts']} of {repo.settings['max_fix_attempts']}")
        if story["attempts"] >= int(repo.settings["max_fix_attempts"]):
            print("LIMIT REACHED: park this story (`story.sh park \"<why>\"`).")
    else:
        story[a.field] = a.value
        print(f"{t}: {a.field} = {a.value}")
    write_json(sf, story)


def cmd_story_park(repo, a):
    t, sf, story = load_current_story(repo)
    story.update({"status": "parked", "parked_reason": a.reason, "parked_at": now_iso()})
    story.setdefault("history", []).append({"at": now_iso(), "event": f"parked: {a.reason}"})
    write_json(sf, story)
    reg = repo.registry()
    reg["stories"].setdefault(t, {}).update(status="parked", parked_reason=a.reason, updated=now_iso())
    repo.save_registry(reg)
    git(["add", "-A"], cwd=repo.root)
    if out(["diff", "--cached", "--name-only"], cwd=repo.root):
        git(["-c", "core.hooksPath=/dev/null", "commit", "-q", "--no-verify", "-m", f"wip({t}): parked - {a.reason}"[:120]],
            cwd=repo.root)
    if repo.has_remote():
        git(["push", "-q", "-u", "origin", story["branch"]], cwd=repo.root, check=False)
    notify = os.path.join(repo.root, ".claude", "hooks", "notify.sh")
    if os.path.exists(notify):
        subprocess.run(["bash", notify, "park", f"{t} parked: {a.reason}"], cwd=repo.root)
    print(f"PARKED {t}: {a.reason}\nWork is saved on branch {story['branch']}. "
          f"Linear: move {t} to Blocked, add label needs-human, comment the reason.")


def conflicted_files(cwd):
    return [l for l in out(["diff", "--name-only", "--diff-filter=U"], cwd=cwd).splitlines() if l]


def cmd_story_merge(repo, a):
    """Merge-lock -> rebase on origin/main -> tests -> mark done -> push -> merge PR (auto or after CI) -> unlock."""
    t, sf, story = load_current_story(repo)
    s = repo.settings
    if not repo.has_remote():
        die("No 'origin' remote. Stage 0 should have created the private GitHub repo.")
    if out(["status", "--porcelain", "--untracked-files=no"], cwd=repo.root):
        die("Uncommitted changes on the story branch. Commit them first.")
    pr = run(["gh", "pr", "view", "--json", "number,url,state"], cwd=repo.root, check=False)
    if pr.returncode != 0:
        die("No pull request for this branch yet. Open it first (Stage 10 Part A: `gh pr create`).", 6)
    pr = json.loads(pr.stdout)
    if pr["state"] == "MERGED":
        print(f"PR #{pr['number']} already merged.")
        return finish_merged(repo, t, sf, story, pr)

    lock = Lock(repo, "merge", t, s["merge_lock_stale_minutes"])
    if not lock.acquire(wait_seconds=int(a.wait_minutes) * 60):
        die("Timed out waiting for the merge lock.", 8)
    try:
        git(["fetch", "-q", "origin"], cwd=repo.root)
        print(f"[{t}] rebasing onto origin/main ...")
        res = git(["-c", "core.hooksPath=/dev/null", "rebase", "origin/main"], cwd=repo.root, check=False)
        if res.returncode != 0:
            files = conflicted_files(repo.root)
            git(["rebase", "--abort"], cwd=repo.root, check=False)
            foreign = [f for f in files if f not in UNION_FILES and
                       not any(fnmatch.fnmatch(f, g) or f.startswith(glob_prefix(g) + "/") for g in story.get("touches", []))]
            if foreign:
                die(f"UNEXPECTED CONFLICT in files outside this story's area: {', '.join(foreign)}\n"
                    f"Interactive: stop and tell the user. Autopilot: park the story.", 3)
            die(f"Conflict in this story's own files: {', '.join(files)}\n"
                f"Run `git rebase origin/main`, resolve, re-run tests, commit, then run `story.sh merge` again.", 4)

        if a.test_cmd:
            print(f"[{t}] running tests after rebase: {a.test_cmd}")
            if subprocess.run(a.test_cmd, shell=True, cwd=repo.root).returncode != 0:
                die("Tests FAILED after rebasing onto the latest main. Fix on this branch and re-run `story.sh merge`.", 5)

        story.update({"status": "done", "stage": "merged", "merged_at": now_iso()})
        story.setdefault("history", []).append({"at": now_iso(), "event": "merge"})
        write_json(sf, story)
        git(["add", sf], cwd=repo.root)
        if out(["diff", "--cached", "--name-only"], cwd=repo.root):
            git(["-c", "core.hooksPath=/dev/null", "commit", "-q", "-m", f"chore({t}): mark story done"], cwd=repo.root)
        git(["push", "-q", "--force-with-lease", "-u", "origin", f"HEAD:{story['branch']}"], cwd=repo.root)
        sha = out(["rev-parse", "HEAD"], cwd=repo.root)

        num = str(pr["number"])
        print(f"[{t}] merging PR #{num} ({pr['url']}) once required checks pass ...")
        auto = run(["gh", "pr", "merge", num, "--squash", "--auto", "--match-head-commit", sha], cwd=repo.root, check=False)
        if auto.returncode != 0:
            # Auto-merge unavailable (e.g. private repo on GitHub Free): wait for CI ourselves, then merge.
            print("Auto-merge not available; waiting for CI checks myself ...")
            time.sleep(15)
            checks = run(["gh", "pr", "checks", num, "--watch", "--fail-fast", "-i", "20"], cwd=repo.root, check=False)
            if checks.returncode not in (0, 8) and "no checks reported" not in (checks.stderr + checks.stdout):
                die(f"CI FAILED on PR #{num}. Fix on this branch and re-run `story.sh merge`.\n{checks.stdout[-1500:]}", 7)
            run(["gh", "pr", "merge", num, "--squash", "--match-head-commit", sha], cwd=repo.root)

        deadline = time.time() + int(s["merge_timeout_minutes"]) * 60
        while time.time() < deadline:
            st = run(["gh", "pr", "view", num, "--json", "state,mergeStateStatus,statusCheckRollup"], cwd=repo.root, check=False)
            info = json.loads(st.stdout or "{}")
            if info.get("state") == "MERGED":
                break
            failed = [c for c in info.get("statusCheckRollup", []) or []
                      if (c.get("conclusion") or "").upper() in ("FAILURE", "CANCELLED", "TIMED_OUT")]
            if failed:
                run(["gh", "pr", "merge", num, "--disable-auto"], cwd=repo.root, check=False)
                die(f"CI FAILED on PR #{num}: {', '.join(c.get('name', '?') for c in failed)}. "
                    f"Fix on this branch and re-run `story.sh merge`.", 7)
            time.sleep(20)
        else:
            die(f"PR #{num} not merged after {s['merge_timeout_minutes']} min. Check `gh pr view {num}`.", 9)
        finish_merged(repo, t, sf, story, pr)
    finally:
        lock.release()


def finish_merged(repo, t, sf, story, pr):
    reg = repo.registry()
    reg["stories"].setdefault(t, {}).update(status="done", updated=now_iso(), pr=pr.get("url"))
    repo.save_registry(reg)
    print(f"MERGED {t}: {pr.get('url')}\nNext: Linear -> Done; then from the main checkout run "
          f"`.workflow/scripts/story.sh cleanup {t}` (autopilot does this automatically).")


def cmd_story_cleanup(repo, a):
    t = a.ticket.upper()
    wt = repo.worktree_path(t)
    reg = repo.registry()
    branch = reg["stories"].get(t, {}).get("branch", "")
    if os.path.isdir(wt):
        if out(["status", "--porcelain"], cwd=wt) and not a.force:
            die(f"{wt} has uncommitted changes; use --force to discard.")
        git(["worktree", "remove", "--force", wt], cwd=repo.main_root, check=False)
    git(["worktree", "prune"], cwd=repo.main_root, check=False)
    if branch and reg["stories"].get(t, {}).get("status") == "done":
        git(["branch", "-D", branch], cwd=repo.main_root, check=False)
    if reg["stories"].get(t, {}).get("status") == "running":
        reg["stories"].pop(t, None)
        repo.save_registry(reg)
    if repo.branch(repo.main_root) == "main" and repo.has_remote():
        git(["pull", "-q", "--ff-only", "origin", "main"], cwd=repo.main_root, check=False)
    print(f"Cleaned up {t}.")


def cmd_story_list(repo, a):
    rows = story_states(repo, fetch=not a.no_fetch)
    if a.json:
        print(json.dumps(rows, indent=2))
        return
    if not rows:
        print("No stories in .workflow/backlog.json yet (Stage 5 creates it).")
        return
    waves = compute_waves(rows)
    print(f"{'WAVE':<5}{'TICKET':<10}{'STATUS':<9}{'STAGE':<24}{'PORT':<7}TITLE")
    for r in sorted(rows, key=lambda r: (waves.get(r["ticket"], 99), r["ticket"])):
        port = str(r.get("port") or "") if r["status"] == "running" else ""
        stage = r.get("stage", "") if r["status"] != "done" else ""
        extra = f"  ({r['parked_reason']})" if r["status"] == "parked" and r.get("parked_reason") else ""
        print(f"{waves.get(r['ticket'], ''):<5}{r['ticket']:<10}{r['status']:<9}{stage:<24}{port:<7}{r.get('title', '')}{extra}")


# ----------------------------------------------------------------------------- commands: waves / parallel / claim
def cmd_waves(repo, a):
    stories = repo.backlog().get("stories", [])
    if not stories:
        die("No .workflow/backlog.json stories yet.")
    waves = compute_waves(stories)
    if a.write:
        for s in stories:
            s["wave"] = waves[s["ticket"].upper()]
        bl = repo.backlog()
        bl["stories"] = stories
        write_json(os.path.join(repo.main_root, ".workflow", "backlog.json"), bl)
    by_w = {}
    for s in stories:
        by_w.setdefault(waves[s["ticket"].upper()], []).append(s)
    for w in sorted(by_w):
        print(f"Wave {w}: " + ", ".join(f"{s['ticket']} ({s.get('title', '')})" for s in by_w[w]))


def cmd_ready(repo, a):
    rows = story_states(repo)
    ready, waiting = ready_stories(repo, rows)
    running = [r for r in rows if r["status"] == "running"]
    free = max(0, int(repo.settings["max_parallel_stories"]) - len(running))
    if a.json:
        print(json.dumps({"ready": [r["ticket"] for r in ready], "free_slots": free,
                          "running": [r["ticket"] for r in running],
                          "waiting": [{"ticket": t, "deps": d, "hotspot_clash": c} for t, d, c in waiting],
                          "parked": [r["ticket"] for r in rows if r["status"] == "parked"],
                          "done": [r["ticket"] for r in rows if r["status"] == "done"]}, indent=2))
        return
    print(f"Running ({len(running)}): " + (", ".join(r["ticket"] for r in running) or "none"))
    print(f"Free slots: {free} (max_parallel_stories = {repo.settings['max_parallel_stories']})")
    print("Ready now: " + (", ".join(f"{r['ticket']} {r.get('title', '')}" for r in ready) or "none"))
    for t, d, c in waiting:
        why = []
        if d:
            why.append("waits for " + ", ".join(d))
        if c:
            why.append("shares files with " + ", ".join(c))
        print(f"  not yet: {t} ({'; '.join(why)})")


def cmd_claim(repo, a):
    """Atomically pick the next ready story and start it. Prints the start JSON, exit 1 if nothing is ready."""
    lock = Lock(repo, "claim", f"lane-{a.lane or 0}-{os.getpid()}", 10)
    if not lock.acquire(wait_seconds=600, quiet=True):
        die("Could not get the claim lock.", 2)
    try:
        ready, waiting = ready_stories(repo)
        running = [k for k, v in repo.registry()["stories"].items() if v.get("status") == "running"]
        if len(running) >= int(repo.settings["max_parallel_stories"]) and not a.ignore_cap:
            die("All parallel slots are busy.", 1)
        if not ready:
            die("Nothing ready: " + ("; ".join(f"{t} waits" for t, _, _ in waiting) or "backlog finished"), 1)
        story = ready[0]
        ns = argparse.Namespace(ticket=story["ticket"], slug=story.get("slug"), title=story.get("title"),
                                fix=False, chore=False, lane=a.lane)
        cmd_story_start(repo, ns)
    finally:
        lock.release()


def herdr_split(cwd, command, direction="right", target=None):
    args = ["herdr", "pane", "split"]
    args += [target] if target else ["--current"]
    args += ["--direction", direction, "--cwd", cwd, "--no-focus"]
    res = run(args, check=False)
    if res.returncode != 0:
        return None
    pane_id = None
    try:
        data = json.loads(res.stdout)
        pane_id = (data.get("result", {}).get("pane", {}) or {}).get("pane_id") or data.get("pane_id")
    except Exception:
        m = re.search(r"([A-Za-z0-9:_-]*pane[A-Za-z0-9:_-]*|\b[0-9a-f-]{8,}\b)", res.stdout)
        pane_id = m.group(1) if m else None
    if pane_id:
        run(["herdr", "pane", "run", pane_id, command], check=False)
    return pane_id


def cmd_parallel(repo, a):
    rows = story_states(repo)
    ready, waiting = ready_stories(repo, rows)
    running = [r for r in rows if r["status"] == "running"]
    free = max(0, int(repo.settings["max_parallel_stories"]) - len(running))
    n = min(free, a.count or free, len(ready))
    if n == 0:
        cmd_ready(repo, argparse.Namespace(json=False))
        return
    in_herdr = os.environ.get("HERDR_ENV") == "1" and shutil.which("herdr")
    last_pane = None
    for i, story in enumerate(ready[:n]):
        ns = argparse.Namespace(ticket=story["ticket"], slug=story.get("slug"), title=story.get("title"),
                                fix=False, chore=False, lane=None)
        cmd_story_start(repo, ns)
        wt = repo.worktree_path(story["ticket"])
        launch = f"cd {shlex.quote(wt)} && claude {shlex.quote('/next')}"
        if in_herdr:
            # First Story Session opens to the right of this pane; later ones stack below it (right column).
            last_pane = herdr_split(wt, launch, "right" if last_pane is None else "down", last_pane)
            print(f"Opened Story Session for {story['ticket']} in herdr pane {last_pane or '(unknown id)'}")
        else:
            print(f"Start {story['ticket']} in a new terminal tab:\n  {launch}")
    print("Each Story Session runs /next for its story. Preview ports: `.workflow/scripts/story.sh list`.")


# ----------------------------------------------------------------------------- commands: state commits
def cmd_commit_state(repo, a):
    """Commit workflow/doc changes without ever leaving local main ahead of origin/main."""
    root = repo.root
    paths = a.paths or ["-A"]
    branch = repo.branch()
    state = repo.state()
    protected = state.get("phase_mode", "docs_only") != "docs_only" or "06-story-0-foundation" in state.get("completed_stages", [])

    def stage_and_commit():
        git(["add"] + (["-A"] if paths == ["-A"] else ["--"] + paths), cwd=root)
        if not out(["diff", "--cached", "--name-only"], cwd=root):
            print("Nothing to commit.")
            return False
        git(["commit", "-q", "-m", a.message], cwd=root)
        return True

    if branch not in ("main", "master"):
        if stage_and_commit() and repo.has_remote():
            git(["push", "-q", "-u", "origin", branch], cwd=root, check=False)
        print(f"Committed on {branch}.")
        return
    if not repo.has_remote():
        stage_and_commit()
        print("Committed on local main (no 'origin' remote yet; Stage 0 creates the private GitHub repo).")
        return
    git(["pull", "-q", "--ff-only", "origin", branch], cwd=root, check=False)
    if not protected:
        if stage_and_commit():
            res = git(["push", "-q", "origin", branch], cwd=root, check=False)
            if res.returncode != 0:
                die(f"Push to origin/{branch} failed: {res.stderr.strip()}\nRun `git pull --rebase origin {branch}` then push.")
            print(f"Committed and pushed to origin/{branch} (docs stages push straight away, so main never drifts).")
        return
    # Protected main: short-lived branch + PR + auto-merge, then fast-forward local main.
    tmp = f"chore/workflow-{datetime.datetime.now().strftime('%Y%m%d-%H%M%S')}"
    git(["checkout", "-q", "-b", tmp], cwd=root)
    try:
        if not stage_and_commit():
            git(["checkout", "-q", branch], cwd=root)
            git(["branch", "-D", tmp], cwd=root, check=False)
            return
        git(["push", "-q", "-u", "origin", tmp], cwd=root)
        run(["gh", "pr", "create", "--base", branch, "--head", tmp, "--title", a.message,
             "--body", "Workflow bookkeeping (state/docs). Opened by `.workflow/scripts/commit-state.sh`."], cwd=root)
        res = run(["gh", "pr", "merge", tmp, "--squash", "--auto", "--delete-branch"], cwd=root, check=False)
        if res.returncode != 0:
            run(["gh", "pr", "checks", tmp, "--watch", "-i", "15"], cwd=root, check=False)
            run(["gh", "pr", "merge", tmp, "--squash", "--delete-branch"], cwd=root, check=False)
        deadline = time.time() + 20 * 60
        while time.time() < deadline:
            st = run(["gh", "pr", "view", tmp, "--json", "state"], cwd=root, check=False)
            if '"MERGED"' in (st.stdout or ""):
                break
            time.sleep(15)
    finally:
        git(["checkout", "-q", branch], cwd=root, check=False)
    git(["pull", "-q", "--ff-only", "origin", branch], cwd=root, check=False)
    git(["branch", "-D", tmp], cwd=root, check=False)
    ahead = out(["rev-list", "--count", f"origin/{branch}..{branch}"], cwd=root)
    print(f"Merged via PR from {tmp}; local {branch} is in sync with origin (ahead by {ahead or 0}).")


# ----------------------------------------------------------------------------- commands: misc
ENV_CHECKS = [
    ("AGENT37_API_KEY", "Agent 37 remote CPU/VM offload", "agent37-api-key.md"),
    ("MODAL_TOKEN_ID", "Modal GPU offload (or ~/.modal.toml)", "modal-setup.md"),
    ("CLOUDFLARE_API_TOKEN", "Cloudflare deploys from this machine (CI uses GitHub secrets)", "cloudflare-api-token.md"),
    ("VERCEL_TOKEN", "Vercel deploys from this machine (CI uses GitHub secrets)", "vercel-token.md"),
    ("WORKFLOW_NTFY_TOPIC", "phone push notifications", "macos-notifications.md"),
]


def cmd_check_env(repo, a):
    """Prints ONLY set / not set. Never prints, greps or echoes a credential value."""
    names = a.names or [n for n, _, _ in ENV_CHECKS]
    info = {n: (why, guide) for n, why, guide in ENV_CHECKS}
    for n in names:
        present = bool(os.environ.get(n))
        if n == "MODAL_TOKEN_ID" and not present:
            present = os.path.exists(os.path.expanduser("~/.modal.toml"))
        why, guide = info.get(n, ("", ""))
        hint = f"  -> guide: .workflow/guides/{guide}" if (not present and guide) else ""
        print(f"{n:<24}{'set' if present else 'not set':<9}{why}{hint}")
    if os.environ.get("ANTHROPIC_API_KEY"):
        print("NOTE: ANTHROPIC_API_KEY is set: headless/autopilot runs would bill the API instead of your subscription "
              "(autopilot unsets it for its own runs).")
    gh = run(["gh", "auth", "status"], check=False) if shutil.which("gh") else None
    print(f"{'gh (GitHub CLI) login':<24}{'ok' if gh and gh.returncode == 0 else 'not logged in':<9}"
          + ("" if gh and gh.returncode == 0 else "  -> run: gh auth login"))


def cmd_friction(repo, a):
    st = repo.state(repo.main_root)
    stage = st.get("current_stage", "")
    t = repo.current_ticket()
    line = f"{datetime.date.today().isoformat()} | {stage}{(' ' + t) if t else ''} | {a.text}\n"
    with open(os.path.join(repo.root, ".workflow", "friction.log"), "a", encoding="utf-8") as f:
        f.write(line)
    print("Logged friction: " + line.strip())


def parse_assumptions(path):
    rows = []
    try:
        with open(path, encoding="utf-8") as f:
            for line in f:
                cells = [c.strip() for c in line.strip().strip("|").split("|")]
                if len(cells) >= 6 and re.match(r"^\d{4}-\d{2}-\d{2}$", cells[0]):
                    rows.append({"date": cells[0], "stage": cells[1], "type": cells[2], "statement": cells[3],
                                 "status": cells[4].lower(), "link": cells[5]})
    except FileNotFoundError:
        pass
    return rows


def cmd_assumptions(repo, a):
    rows = parse_assumptions(os.path.join(repo.root, "docs", "ASSUMPTIONS.md"))
    sel = [r for r in rows if not a.stage or r["stage"].lower() == a.stage.lower()]
    bad = [r for r in sel if r["status"] not in ("open", "confirmed", "wrong")]
    opened = [r for r in sel if r["status"] == "open"]
    if a.check:
        if bad:
            for r in bad:
                print(f"MISSING STATUS: [{r['stage']}] {r['statement']}")
            sys.exit(1)
        print(f"Assumptions OK ({len(sel)} entries{' for ' + a.stage if a.stage else ''}, {len(opened)} open).")
        return
    for r in (opened if a.open else sel):
        print(f"[{r['status']}] {r['stage']} {r['type']}: {r['statement']} {r['link']}")
    if not sel:
        print("No entries.")


def cmd_version(repo, a):
    mine = (open(os.path.join(repo.main_root, ".workflow", "VERSION")).read().strip()
            if os.path.exists(os.path.join(repo.main_root, ".workflow", "VERSION")) else "unknown")
    src = (read_json(os.path.join(repo.main_root, ".workflow", "kit-source.json"), {}) or {}).get("path", "")
    latest = ""
    if src and os.path.exists(os.path.join(src, "VERSION")):
        latest = open(os.path.join(src, "VERSION")).read().strip()
    if a.quiet:
        if latest and latest != mine:
            print(f"Workflow kit update available: {mine} -> {latest}. Run: {src}/install.sh {repo.main_root} --upgrade")
        return
    print(f"installed: {mine}  kit: {latest or '(kit path unknown)'}  source: {src or '-'}")


def main():
    p = argparse.ArgumentParser(prog="wf")
    sub = p.add_subparsers(dest="cmd", required=True)

    st = sub.add_parser("story")
    ss = st.add_subparsers(dest="sub", required=True)
    x = ss.add_parser("start"); x.add_argument("ticket"); x.add_argument("slug", nargs="?")
    x.add_argument("--title"); x.add_argument("--fix", action="store_true"); x.add_argument("--chore", action="store_true")
    x.add_argument("--lane")
    x = ss.add_parser("stage"); x.add_argument("target", nargs="?", default="next")
    x = ss.add_parser("set"); x.add_argument("field"); x.add_argument("value", nargs="?", default="")
    x = ss.add_parser("park"); x.add_argument("reason")
    x = ss.add_parser("merge"); x.add_argument("--test-cmd", default=""); x.add_argument("--wait-minutes", default="120")
    x = ss.add_parser("cleanup"); x.add_argument("ticket"); x.add_argument("--force", action="store_true")
    x = ss.add_parser("list"); x.add_argument("--json", action="store_true"); x.add_argument("--no-fetch", action="store_true")

    x = sub.add_parser("waves"); x.add_argument("--write", action="store_true")
    x = sub.add_parser("ready"); x.add_argument("--json", action="store_true")
    x = sub.add_parser("claim"); x.add_argument("--lane"); x.add_argument("--ignore-cap", action="store_true")
    x = sub.add_parser("parallel"); x.add_argument("count", nargs="?", type=int, default=0)
    x = sub.add_parser("commit-state"); x.add_argument("message"); x.add_argument("paths", nargs="*")
    x = sub.add_parser("check-env"); x.add_argument("names", nargs="*")
    x = sub.add_parser("friction"); x.add_argument("text")
    x = sub.add_parser("assumptions"); x.add_argument("--stage"); x.add_argument("--check", action="store_true")
    x.add_argument("--open", action="store_true")
    x = sub.add_parser("version"); x.add_argument("--quiet", action="store_true")

    a = p.parse_args()
    repo = Repo()
    if a.cmd == "story":
        {"start": cmd_story_start, "stage": cmd_story_stage, "set": cmd_story_set, "park": cmd_story_park,
         "merge": cmd_story_merge, "cleanup": cmd_story_cleanup, "list": cmd_story_list}[a.sub](repo, a)
    else:
        {"waves": cmd_waves, "ready": cmd_ready, "claim": cmd_claim, "parallel": cmd_parallel,
         "commit-state": cmd_commit_state, "check-env": cmd_check_env, "friction": cmd_friction,
         "assumptions": cmd_assumptions, "version": cmd_version}[a.cmd.replace("_", "-")](repo, a)


if __name__ == "__main__":
    main()
