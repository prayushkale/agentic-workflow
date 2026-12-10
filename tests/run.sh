#!/usr/bin/env bash
# Kit self-test. Runs entirely in a temp dir with a local bare "origin" and a fake `gh` (no network, no GitHub).
# Usage: tests/run.sh            (uses /bin/bash = macOS bash 3.2 on purpose)
set -uo pipefail

KIT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0
ok()   { PASS=$((PASS+1)); printf '  \033[32mPASS\033[0m %s\n' "$1"; }
bad()  { FAIL=$((FAIL+1)); printf '  \033[31mFAIL\033[0m %s\n' "$1"; [[ -n "${2:-}" ]] && printf '       %s\n' "$2"; }
expect() { local name="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else bad "$name"; fi; }
expect_not() { local name="$1"; shift; if "$@" >/dev/null 2>&1; then bad "$name"; else ok "$name"; fi; }

# Isolate from the developer's own settings (e.g. WORKFLOW_AUDIO=0 in their shell would skew the notify tests).
for v in $(env | sed -n 's/^\(WORKFLOW_[A-Z0-9_]*\)=.*/\1/p'); do unset "$v"; done
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
export GIT_CONFIG_GLOBAL="$TMP/gitconfig"; printf '[init]\n\tdefaultBranch = main\n' > "$GIT_CONFIG_GLOBAL"

# ---------------------------------------------------------------- fake gh (records calls; PRs merge when asked)
mkdir -p "$TMP/bin"
cat > "$TMP/bin/gh" <<'EOF'
#!/usr/bin/env bash
echo "gh $*" >> "$FAKE_GH_LOG"
st="$FAKE_GH_DIR/pr-state"
case "$1 $2" in
  "auth status") exit 0 ;;
  "pr view")
    if [[ -f "$FAKE_GH_DIR/no-pr" ]]; then echo "no pull requests found" >&2; exit 1; fi
    s="$(cat "$st" 2>/dev/null || echo OPEN)"
    echo "{\"number\": 7, \"url\": \"https://github.com/o/r/pull/7\", \"state\": \"$s\", \"mergeStateStatus\": \"CLEAN\", \"statusCheckRollup\": []}"; exit 0 ;;
  "pr merge")
    # Simulate the merge on the bare origin: squash the PR branch into main.
    echo MERGED > "$st"; exit 0 ;;
  "pr create") echo "https://github.com/o/r/pull/8"; exit 0 ;;
  "pr checks") exit 0 ;;
esac
exit 0
EOF
chmod +x "$TMP/bin/gh"
export PATH="$TMP/bin:$PATH" FAKE_GH_LOG="$TMP/gh.log" FAKE_GH_DIR="$TMP"

hook() {  # hook <project> <tool> <json-input>  -> exit code of stage-gate
  local proj="$1" tool="$2" input="$3"
  printf '{"tool_name":"%s","tool_input":%s}' "$tool" "$input" | CLAUDE_PROJECT_DIR="$proj" /bin/bash "$proj/.claude/hooks/stage-gate.sh" >/dev/null 2>&1
}
setstate() { python3 - "$1/.workflow/state.json" "$2" <<'EOF'
import json, sys
p, kv = sys.argv[1], json.loads(sys.argv[2]); d = json.load(open(p)); d.update(kv); json.dump(d, open(p, "w"), indent=2)
EOF
}

echo "1. Fresh install (--new)"
P="$TMP/app"; git init -q --bare "$TMP/origin.git"
"$KIT/install.sh" "$P" --new >/dev/null
expect "settings.json is valid JSON" python3 -m json.tool "$P/.claude/settings.json"
expect "VERSION stamped" grep -qx "$(cat "$KIT/VERSION")" "$P/.workflow/VERSION"
expect "CLAUDE.md has kit markers" grep -q "WORKFLOW-KIT:BEGIN" "$P/CLAUDE.md"
expect ".gitattributes union merge" grep -q "AI_USAGE.md merge=union" "$P/.gitattributes"
expect "worktrees gitignored" grep -qx ".claude/worktrees/" "$P/.gitignore"
expect "manifest written" grep -q ".workflow/scripts/wf.py" "$P/.workflow/kit-manifest.txt"
cp "$P/.claude/settings.json" "$TMP/s1"; "$KIT/install.sh" "$P" --upgrade >/dev/null
expect "re-running is idempotent (settings unchanged)" diff -q "$TMP/s1" "$P/.claude/settings.json"
expect "no duplicate Stop hooks after re-run" python3 -c "import json,sys; d=json.load(open('$P/.claude/settings.json')); sys.exit(0 if sum(len(e['hooks']) for e in d['hooks']['Stop'])==2 else 1)"

echo "2. Stage-gate (docs_only, Stages 0-5)"
cd "$P" && git add -A && git commit -qm init && git remote add origin "$TMP/origin.git" && git push -q -u origin main
expect_not "blocks writing src/ in docs stage" hook "$P" Write '{"file_path":"src/app.ts"}'
expect     "allows docs/ in docs stage" hook "$P" Write '{"file_path":"docs/x.md"}'
expect     "allows .workflow/backlog.json in docs stage" hook "$P" Write '{"file_path":".workflow/backlog.json"}'
expect_not "blocks npm install in docs stage" hook "$P" Bash '{"command":"npm install react"}'
expect     "allows git commit on main in docs stage" hook "$P" Bash '{"command":"git commit -m docs"}'
expect_not "always blocks force-push to main" hook "$P" Bash '{"command":"git push --force origin main"}'

echo "3. Stage-gate (code stages)"
setstate "$P" '{"current_stage":"07-implement-story","phase_mode":"code_locked_to_ticket","completed_stages":["06-story-0-foundation"]}'
expect_not "blocks git commit on local main" hook "$P" Bash '{"command":"git commit -m x"}'
expect_not "blocks editing src on main" hook "$P" Write '{"file_path":"src/app.ts"}'
expect     "allows state/docs edits on main" hook "$P" Edit '{"file_path":"docs/ASSUMPTIONS.md"}'
expect_not "blocks wrangler deploy" hook "$P" Bash '{"command":"npx wrangler deploy"}'
expect     "commit-state.sh is not mistaken for git commit" hook "$P" Bash '{"command":".workflow/scripts/commit-state.sh \"chore: x\""}'
expect_not "autopilot: blocks paid compute" env WORKFLOW_AUTOPILOT=1 bash -c "printf '%s' '{\"tool_name\":\"Bash\",\"tool_input\":{\"command\":\"python3 .workflow/scripts/modal-run.py --gpu T4\"}}' | CLAUDE_PROJECT_DIR='$P' /bin/bash '$P/.claude/hooks/stage-gate.sh'"
expect     "daytime: paid compute allowed" hook "$P" Bash '{"command":"python3 .workflow/scripts/modal-run.py --gpu T4"}'
setstate "$P" '{"current_stage":"00-init","phase_mode":"docs_only","completed_stages":[]}'
git -C "$P" checkout -q -- .workflow/state.json 2>/dev/null || true

echo "4. Stories: backlog, waves, ready, start"
cat > "$P/.workflow/backlog.json" <<'EOF'
{"stories": [
 {"ticket": "ENG-1", "title": "Foundation", "slug": "foundation", "depends_on": [], "touches": ["package.json", "src/shell/**"], "ui": false},
 {"ticket": "ENG-2", "title": "Login", "slug": "login", "depends_on": ["ENG-1"], "touches": ["src/auth/**"], "ui": true},
 {"ticket": "ENG-3", "title": "Dashboard", "slug": "dash", "depends_on": ["ENG-1"], "touches": ["src/dash/**"], "ui": true},
 {"ticket": "ENG-4", "title": "Dash chart", "slug": "chart", "depends_on": ["ENG-1"], "touches": ["src/dash/chart/**"], "ui": true}
]}
EOF
W="$(python3 "$P/.workflow/scripts/wf.py" waves)"
expect "wave 1 is Story 0 alone" grep -qx "Wave 1: ENG-1 (Foundation)" <<<"$W"
expect "ENG-4 shares files with ENG-3 so goes to a later wave" grep -q "Wave 3: ENG-4" <<<"$W"
setstate "$P" '{"current_stage":"07-implement-story","phase_mode":"code_locked_to_ticket","completed_stages":["06-story-0-foundation"]}'
# Mark ENG-1 merged on origin/main
mkdir -p "$P/.workflow/stories" && echo '{"ticket":"ENG-1","status":"done"}' > "$P/.workflow/stories/ENG-1.json"
(cd "$P" && git add -A && git commit -qm "story0 done" && git push -q origin main)
R="$(cd "$P" && .workflow/scripts/ready.sh --json)"
expect "ENG-2 and ENG-3 ready after Story 0" python3 -c "import json,sys; d=json.loads(sys.argv[1]); sys.exit(0 if d['ready']==['ENG-2','ENG-3'] else 1)" "$R"
S="$(cd "$P" && .workflow/scripts/story.sh start ENG-2)"
WT="$P/.claude/worktrees/ENG-2"
expect "worktree created on feat/eng-2-login" test "$(git -C "$WT" rev-parse --abbrev-ref HEAD)" = "feat/eng-2-login"
expect "story file starts at stage 07 with port 5173" python3 -c "import json,sys; d=json.load(open('$WT/.workflow/stories/ENG-2.json')); sys.exit(0 if d['stage']=='07-implement-story' and d['port']==5173 else 1)"
(cd "$P" && .workflow/scripts/story.sh start ENG-3 >/dev/null)
expect "second story gets port 5174" python3 -c "import json,sys; d=json.load(open('$P/.claude/worktrees/ENG-3/.workflow/stories/ENG-3.json')); sys.exit(0 if d['port']==5174 else 1)"
R="$(cd "$P" && .workflow/scripts/ready.sh --json)"
expect "ENG-4 waits (shares files with running ENG-3)" python3 -c "import json,sys; d=json.loads(sys.argv[1]); sys.exit(0 if d['ready']==[] and any(w['ticket']=='ENG-4' and w['hotspot_clash'] for w in d['waiting']) else 1)" "$R"
expect "hook: editing src in story worktree allowed" hook "$P" Write "{\"file_path\":\"$WT/src/auth/login.ts\"}"
expect "hook: git -C <worktree> commit allowed" hook "$P" Bash "{\"command\":\"git -C $WT commit -m x\"}"
(cd "$WT" && .workflow/scripts/story.sh stage next >/dev/null)
expect "story stage advances 07 -> 08" grep -q '"08-verify-and-browser"' "$WT/.workflow/stories/ENG-2.json"

echo "5. Merge lock: rebase, unexpected conflict, merge"
# ENG-2 edits its own file + a file outside its area; main moves underneath with a conflicting change.
mkdir -p "$WT/src/auth" && echo "login" > "$WT/src/auth/login.ts" && echo "story change" > "$WT/README.md"
(cd "$WT" && git add -A && git commit -qm "feat: login" && git push -q -u origin HEAD)
echo "main change" > "$P/README.md"; (cd "$P" && git add README.md && git -c core.hooksPath=/dev/null commit -qm "readme" && git push -q origin main)
rm -f "$TMP/pr-state"
(cd "$WT" && .workflow/scripts/story.sh merge --wait-minutes 1 >/dev/null 2>&1); rc=$?
expect "unexpected conflict outside touches -> exit 3" test "$rc" = 3
expect "merge lock released after failure" test ! -d "$(git -C "$P" rev-parse --git-common-dir)/workflow-locks/merge.lock"
(cd "$WT" && git reset -q --hard HEAD~1 && mkdir -p src/auth && echo "login" > src/auth/login.ts && git add -A && git commit -qm "feat: login only" && git push -q -f origin HEAD)
(cd "$WT" && .workflow/scripts/story.sh merge --test-cmd "true" --wait-minutes 1 >/dev/null 2>&1); rc=$?
expect "clean rebase + tests + merge -> exit 0" test "$rc" = 0
expect "story file marked done on the branch" grep -q '"status": "done"' "$WT/.workflow/stories/ENG-2.json"
expect "merge used --squash --auto --match-head-commit" grep -q "pr merge 7 --squash --auto --match-head-commit" "$TMP/gh.log"
(cd "$P" && .workflow/scripts/story.sh cleanup ENG-2 >/dev/null 2>&1)
expect "cleanup removed the worktree" test ! -d "$WT"
touch "$TMP/no-pr"; (cd "$P/.claude/worktrees/ENG-3" && .workflow/scripts/story.sh merge >/dev/null 2>&1); rc=$?; rm -f "$TMP/no-pr"
expect "merge without a PR -> exit 6" test "$rc" = 6

echo "6. commit-state routing"
Q="$TMP/docsproj"; "$KIT/install.sh" "$Q" --new >/dev/null; git init -q --bare "$TMP/q.git"
(cd "$Q" && git add -A && git commit -qm init && git remote add origin "$TMP/q.git" && git push -q -u origin main)
echo "x" > "$Q/docs/note.md"; (cd "$Q" && .workflow/scripts/commit-state.sh "docs: note" docs/note.md >/dev/null)
expect "docs stage: committed AND pushed (main never ahead)" test "$(git -C "$Q" rev-list --count origin/main..main)" = 0
setstate "$Q" '{"phase_mode":"code_locked_to_ticket","completed_stages":["06-story-0-foundation"]}'
: > "$TMP/gh.log"; echo "y" > "$Q/docs/note.md"
(cd "$Q" && .workflow/scripts/commit-state.sh "chore(workflow): state" >/dev/null 2>&1)
expect "protected main: went through a PR" grep -q "pr create --base main --head chore/workflow-" "$TMP/gh.log"
expect "protected main: back on main afterwards" test "$(git -C "$Q" rev-parse --abbrev-ref HEAD)" = main

echo "7. Status line, autopilot gate, check-env"
SL="$(cd "$P/.claude/worktrees/ENG-3" && echo '{"model":{"display_name":"Opus 5.5"},"context_window":{"used_percentage":23.4},"rate_limits":{"five_hour":{"used_percentage":41},"seven_day":{"used_percentage":12}},"cost":{"total_cost_usd":1.82},"workspace":{"current_dir":"'"$P/.claude/worktrees/ENG-3"'"}}' | bash "$P/.claude/statusline.sh")"
expect "status line shows stage, ticket, preview, usage" grep -q "07 · ENG-3 · ▶ .*localhost:5174.* · opus · ctx 23% · 5h 41% · wk 12% · \$1.82" <<<"$SL"
G="$(cd "$P/.claude/worktrees/ENG-3" && echo '{}' | CLAUDE_PROJECT_DIR="$P/.claude/worktrees/ENG-3" WORKFLOW_AUTOPILOT_STORY=ENG-3 bash "$P/.claude/hooks/autopilot-gate.sh")"
expect "autopilot gate blocks unfinished story" grep -q '"decision": "block"' <<<"$G"
G="$(echo '{}' | CLAUDE_PROJECT_DIR="$P" bash "$P/.claude/hooks/autopilot-gate.sh")"
expect "autopilot gate silent outside autopilot" test -z "$G"
E="$(AGENT37_API_KEY=fake-test-value-SECRETVALUE "$P/.workflow/scripts/check-env.sh")"
expect "check-env never prints a value" bash -c '! grep -q SECRETVALUE <<<"$1" && grep -q "AGENT37_API_KEY *set" <<<"$1"' _ "$E"
expect "notify.sh runs under bash 3.2 (no unbound array)" bash -c "echo '{\"message\":\"hi\"}' | CLAUDE_PROJECT_DIR='$P' WORKFLOW_AUDIO=0 /bin/bash '$P/.claude/hooks/notify.sh' attention"
expect "session banner runs" bash -c "echo '{}' | CLAUDE_PROJECT_DIR='$P' /bin/bash '$P/.claude/hooks/session-banner.sh'"

if [[ "$(uname -s)" == "Darwin" ]]; then
  # Fake audio tools + a fake Kitten venv python, so we can see which speech path the hook took.
  AUD="$TMP/audio.log"
  for t in afplay say osascript; do printf '#!/bin/sh\necho "%s $*" >> "%s"\n' "$t" "$AUD" > "$TMP/bin/$t"; chmod +x "$TMP/bin/$t"; done
  mkdir -p "$TMP/tts/venv/bin"
  cat > "$TMP/tts/venv/bin/python" <<EOF
#!/bin/sh
echo "kitten \$*" >> "$AUD"
[ -n "\$FAKE_TTS_FAIL" ] && exit 1
while [ \$# -gt 0 ]; do [ "\$1" = "--out" ] && printf RIFF > "\$2"; shift; done
EOF
  chmod +x "$TMP/tts/venv/bin/python"
  speak() {  # speak <env...> : run notify.sh attention, wait for the detached audio job, print the log
    : > "$AUD"
    echo '{"message":"Needs input."}' | env -u SSH_CONNECTION CLAUDE_PROJECT_DIR="$P" WORKFLOW_TTS_HOME="$TMP/tts" "$@" /bin/bash "$P/.claude/hooks/notify.sh" attention
    for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
      grep -qE '^(say |afplay .*line\.wav)' "$AUD" 2>/dev/null && break; sleep 0.25
    done
    cat "$AUD"
  }
  A="$(speak)"
  expect "notify: Kitten installed -> plays rendered wav, no say" bash -c 'grep -q "^kitten .*--voice Jasper" <<<"$1" && grep -q "^afplay .*line\.wav" <<<"$1" && ! grep -q "^say " <<<"$1"' _ "$A"
  A="$(speak FAKE_TTS_FAIL=1)"
  expect "notify: Kitten fails -> falls back to say" bash -c 'grep -q "^kitten " <<<"$1" && grep -q "^say " <<<"$1"' _ "$A"
  A="$(speak WORKFLOW_TTS=say WORKFLOW_AUDIO_VOICE=Daniel)"
  expect "notify: WORKFLOW_TTS=say skips Kitten" bash -c '! grep -q "^kitten " <<<"$1" && grep -q "^say -v Daniel" <<<"$1"' _ "$A"
  A="$(speak WORKFLOW_SPEECH=0)"
  expect "notify: WORKFLOW_SPEECH=0 -> chime only" bash -c '! grep -qE "^(kitten|say) " <<<"$1" && grep -q "^afplay .*Sosumi" <<<"$1"' _ "$A"
  expect "tts-setup.sh is valid bash 3.2" /bin/bash -n "$P/.workflow/scripts/tts-setup.sh"
fi

echo "8. Upgrade a v1 install (from git history)"
V1="$TMP/v1kit"; mkdir -p "$V1"; git -C "$KIT" archive 9cc23c1 install.sh template | tar -x -C "$V1" 2>/dev/null || git -C "$KIT" archive bd439a9 install.sh template | tar -x -C "$V1"
O="$TMP/oldproj"; mkdir -p "$O"; printf '# My project rules\n- use pnpm\n' > "$O/CLAUDE.md"; echo '{}' > "$O/package.json"
bash "$V1/install.sh" "$O" --existing >/dev/null
setstate "$O" '{"current_stage":"07-implement-story","phase_mode":"code_locked_to_ticket","active_ticket":"ENG-9"}'
"$KIT/install.sh" "$O" >/dev/null
expect "auto-detected upgrade + kept stage" python3 -c "import json,sys; d=json.load(open('$O/.workflow/state.json')); sys.exit(0 if d['current_stage']=='07-implement-story' and d['active_ticket']=='ENG-9' and d['schema_version']==3 else 1)"
expect "v1 CLAUDE.md migrated to marked block" grep -q "WORKFLOW-KIT:END" "$O/CLAUDE.md"
expect "project's own CLAUDE.md rules preserved" grep -q "use pnpm" "$O/CLAUDE.md"
expect "only one kit block" test "$(grep -c 'WORKFLOW-KIT:BEGIN' "$O/CLAUDE.md")" = 1
expect "v1 Notification hook replaced (no unmatched entry left)" python3 -c "import json,sys; d=json.load(open('$O/.claude/settings.json')); sys.exit(0 if all('matcher' in e for e in d['hooks']['Notification']) else 1)"
expect "new commands present" test -f "$O/.claude/commands/autopilot-story.md"
expect "usage table added to AI_USAGE.md" grep -q "Usage per Stage / Story" "$O/AI_USAGE.md"
cp "$O/CLAUDE.md" "$TMP/c1"; "$KIT/install.sh" "$O" --upgrade >/dev/null
expect "second upgrade leaves CLAUDE.md unchanged" diff -q "$TMP/c1" "$O/CLAUDE.md"

echo "9. One-line installer (get.sh)"
SRC="$TMP/kitsrc"; mkdir -p "$SRC"
cp -R "$KIT/install.sh" "$KIT/bootstrap-vm.sh" "$KIT/VERSION" "$KIT/lib" "$KIT/template" "$SRC/"
(cd "$SRC" && git init -q && git add -A && git commit -qm kit)
KH="$TMP/kithome"; GP="$TMP/getproj"
AGENTIC_WORKFLOW_HOME="$KH" AGENTIC_WORKFLOW_REPO="$SRC" /bin/bash "$KIT/get.sh" "$GP" --new >/dev/null 2>&1
expect "get.sh clones the kit" test -f "$KH/install.sh"
expect "get.sh installs into the project" test -f "$GP/.workflow/state.json" -a -f "$GP/.claude/settings.json"
echo "9.9.9" > "$SRC/VERSION"; (cd "$SRC" && git commit -qam bump)
AGENTIC_WORKFLOW_HOME="$KH" AGENTIC_WORKFLOW_REPO="$SRC" /bin/bash "$KIT/get.sh" >/dev/null 2>&1
expect "re-running get.sh updates the kit" grep -qx "9.9.9" "$KH/VERSION"
mkdir -p "$TMP/notgit"
expect_not "get.sh refuses a non-git AGENTIC_WORKFLOW_HOME" env AGENTIC_WORKFLOW_HOME="$TMP/notgit" AGENTIC_WORKFLOW_REPO="$SRC" /bin/bash "$KIT/get.sh"

echo
echo "Result: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
