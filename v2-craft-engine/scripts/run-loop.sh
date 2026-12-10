#!/usr/bin/env bash
set -euo pipefail

AGENT_CMD="${AGENT_CMD:-claude}" # claude | codex
BRANCH="${AUTONOMOUS_BRANCH:-autonomous/dev}"
STOP_FILE=".agent-memory/STOP"
LOG_FILE=".agent-memory/runner.log"
VERDICT_FILE=".agent-memory/audit-verdict.json"
SLEEP_SECONDS="${SLEEP_SECONDS:-20}"
MAX_CONSECUTIVE_FAILURES="${MAX_CONSECUTIVE_FAILURES:-5}"
SKILL_DIR="${SKILL_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

mkdir -p .agent-memory
rm -f "$STOP_FILE" "$VERDICT_FILE"

require_clean_tree() {
  if ! git diff --quiet || ! git diff --cached --quiet || [ -n "$(git ls-files --others --exclude-standard)" ]; then
    echo "[$(date -u)] ABORT: Working tree has uncommitted or untracked files. Commit or stash your work before running FlowState." | tee -a "$LOG_FILE"
    exit 1
  fi
}

require_clean_tree

if ! git rev-parse --verify "$BRANCH" >/dev/null 2>&1; then
  git checkout -b "$BRANCH"
else
  git checkout "$BRANCH"
fi

run_agent() {
  local prompt="$1"
  if [ "$AGENT_CMD" = "claude" ]; then
    claude -p "$prompt" --dangerously-skip-permissions 2>&1 | tee -a "$LOG_FILE"
    return "${PIPESTATUS[0]}"
  elif [ "$AGENT_CMD" = "codex" ]; then
    codex exec --full-auto "$prompt" 2>&1 | tee -a "$LOG_FILE"
    return "${PIPESTATUS[0]}"
  else
    echo "Unsupported AGENT_CMD: $AGENT_CMD" | tee -a "$LOG_FILE"
    return 1
  fi
}

read_verdict() {
  node -e 'const fs=require("fs");try{const d=JSON.parse(fs.readFileSync(process.argv[1],"utf8"));process.stdout.write(d.verdict==="APPROVE"?"APPROVE":"REJECT");}catch{process.stdout.write("REJECT");}' "$VERDICT_FILE"
}

append_rejection_lessons() {
  node -e 'const fs=require("fs");let msg="Auditor rejected without structured verdict file.";try{const d=JSON.parse(fs.readFileSync(process.argv[1],"utf8"));const list=(d.lessons||[]).join("; ");msg=(d.reason||"Rejected")+(list?" | "+list:"");}catch{}fs.appendFileSync(".agent-memory/LESSONS.md","- ["+new Date().toISOString()+"] Cycle "+process.argv[2]+" REJECTED: "+msg+"\n");' "$VERDICT_FILE" "$1"
}

failures=0
cycle=1

echo "[$(date -u)] Code-Agent FlowState v2 started on branch $BRANCH." | tee -a "$LOG_FILE"

while true; do
  if [ -f "$STOP_FILE" ]; then
    echo "[$(date -u)] Stop signal detected. Exiting cleanly." | tee -a "$LOG_FILE"
    exit 0
  fi

  require_clean_tree
  PRE_HEAD=$(git rev-parse HEAD)
  rm -f "$VERDICT_FILE"

  echo "[$(date -u)] === CYCLE $cycle: BUILDER PASS ===" | tee -a "$LOG_FILE"
  BUILDER_PROMPT="You are running Cycle $cycle. Follow $SKILL_DIR/SKILL.md, $SKILL_DIR/protocols/JUDGMENT.md, and $SKILL_DIR/protocols/RESEARCH.md. Follow the mandatory 5-cycle cadence (80% improvement, 20% new features). Complete one scoped change, verify in browser using $SKILL_DIR/scripts/audit-system.mjs, commit locally (do not push), update memory, and exit."

  set +e
  run_agent "$BUILDER_PROMPT"
  build_status=$?
  set -e

  POST_HEAD=$(git rev-parse HEAD)
  if [ "$build_status" -ne 0 ] || [ "$PRE_HEAD" = "$POST_HEAD" ]; then
    git reset --hard "$PRE_HEAD" >/dev/null 2>&1 || true
    git clean -fd --exclude=.agent-memory >/dev/null 2>&1 || true
    failures=$((failures + 1))
    echo "[$(date -u)] Builder failed or produced no commit (status=$build_status, failures=$failures/$MAX_CONSECUTIVE_FAILURES)." | tee -a "$LOG_FILE"
    if [ "$failures" -ge "$MAX_CONSECUTIVE_FAILURES" ]; then
      echo "[$(date -u)] Circuit breaker tripped. Stopping loop." | tee -a "$LOG_FILE"
      exit 1
    fi
    sleep $((SLEEP_SECONDS * failures))
    continue
  fi

  echo "[$(date -u)] === CYCLE $cycle: ADVERSARIAL AUDITOR PASS ===" | tee -a "$LOG_FILE"
  AUDITOR_PROMPT="Follow $SKILL_DIR/protocols/AUDITOR.md strictly. Inspect git diff $PRE_HEAD..HEAD, run $SKILL_DIR/scripts/audit-system.mjs, compare against .agent-memory/METRICS.json, and write your verdict JSON to .agent-memory/audit-verdict.json. Do NOT run git push, git reset, or git commit."

  set +e
  run_agent "$AUDITOR_PROMPT"
  set -e

  verdict=$(read_verdict)
  if [ "$verdict" = "APPROVE" ]; then
    git push origin "$BRANCH" 2>&1 | tee -a "$LOG_FILE"
    echo "[$(date -u)] Cycle $cycle APPROVED and pushed ($POST_HEAD)." | tee -a "$LOG_FILE"
    failures=0
  else
    echo "[$(date -u)] Cycle $cycle REJECTED by Auditor. Reverting to $PRE_HEAD." | tee -a "$LOG_FILE"
    append_rejection_lessons "$cycle"
    git reset --hard "$PRE_HEAD"
    git clean -fd --exclude=.agent-memory >/dev/null 2>&1 || true
    git add .agent-memory/LESSONS.md && git commit -m "chore(audit): log cycle $cycle rejection lessons" >/dev/null 2>&1 || true
    failures=0
  fi

  rm -f "$VERDICT_FILE"
  cycle=$((cycle + 1))
  sleep "$SLEEP_SECONDS"
done
