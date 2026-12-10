#!/usr/bin/env bash
set -euo pipefail

if [ "${1:-}" = "--daemon" ]; then
  mkdir -p .agent-memory
  rm -f .agent-memory/STOP
  nohup "$0" >> .agent-memory/runner.log 2>&1 < /dev/null &
  echo $! > .agent-memory/runner.pid
  echo "[flowstate] Started v2 background daemon (PID $!). Logs: tail -f .agent-memory/runner.log | Stop: touch .agent-memory/STOP"
  exit 0
fi

AGENT_CMD="${AGENT_CMD:-auto}" # auto | agy | copilot | claude | codex
BRANCH="${AUTONOMOUS_BRANCH:-autonomous/dev}"
STOP_FILE=".agent-memory/STOP"
LOG_FILE=".agent-memory/runner.log"
VERDICT_FILE=".agent-memory/audit-verdict.json"
SLEEP_SECONDS="${SLEEP_SECONDS:-20}"
MAX_CONSECUTIVE_FAILURES="${MAX_CONSECUTIVE_FAILURES:-5}"
SKILL_DIR="${SKILL_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

mkdir -p .agent-memory
rm -f "$STOP_FILE" "$VERDICT_FILE"

resolve_agent_cli() {
  if [ "$AGENT_CMD" != "auto" ]; then
    echo "$AGENT_CMD"
    return 0
  fi
  for candidate in agy copilot claude codex; do
    if command -v "$candidate" >/dev/null 2>&1; then
      echo "$candidate"
      return 0
    fi
  done
  echo "ERROR: No supported coding agent CLI found on PATH (checked: agy, copilot, claude, codex)." | tee -a "$LOG_FILE"
  echo "Install Antigravity CLI (agy), GitHub Copilot CLI (copilot), Claude Code (claude), or Codex CLI (codex)." | tee -a "$LOG_FILE"
  exit 1
}

AGENT_CMD=$(resolve_agent_cli)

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
  case "$AGENT_CMD" in
    agy|antigravity)
      agy -p "$prompt" --dangerously-skip-permissions 2>&1 | tee -a "$LOG_FILE"
      return "${PIPESTATUS[0]}"
      ;;
    copilot)
      COPILOT_ALLOW_ALL=true copilot -p "$prompt" --allow-all --no-ask-user 2>&1 | tee -a "$LOG_FILE"
      return "${PIPESTATUS[0]}"
      ;;
    claude)
      claude -p "$prompt" --dangerously-skip-permissions 2>&1 | tee -a "$LOG_FILE"
      return "${PIPESTATUS[0]}"
      ;;
    codex)
      codex exec --full-auto "$prompt" 2>&1 | tee -a "$LOG_FILE"
      return "${PIPESTATUS[0]}"
      ;;
    *)
      echo "Unsupported AGENT_CMD: $AGENT_CMD (use agy, copilot, claude, or codex)" | tee -a "$LOG_FILE"
      return 1
      ;;
  esac
}

read_verdict() {
  node -e 'const fs=require("fs");try{const d=JSON.parse(fs.readFileSync(process.argv[1],"utf8"));process.stdout.write(d.verdict==="APPROVE"?"APPROVE":"REJECT");}catch{process.stdout.write("REJECT");}' "$VERDICT_FILE"
}

append_rejection_lessons() {
  node -e 'const fs=require("fs");let msg="Auditor rejected without structured verdict file.";try{const d=JSON.parse(fs.readFileSync(process.argv[1],"utf8"));const list=(d.lessons||[]).join("; ");msg=(d.reason||"Rejected")+(list?" | "+list:"");}catch{}fs.appendFileSync(".agent-memory/LESSONS.md","- ["+new Date().toISOString()+"] Cycle "+process.argv[2]+" REJECTED: "+msg+"\n");' "$VERDICT_FILE" "$1"
}

failures=0
cycle=1

echo "[$(date -u)] Code-Agent FlowState v3.3 (v2 engine, cli=$AGENT_CMD) started on branch $BRANCH." | tee -a "$LOG_FILE"

while true; do
  if [ -f "$STOP_FILE" ]; then
    echo "[$(date -u)] Stop signal detected. Exiting cleanly." | tee -a "$LOG_FILE"
    exit 0
  fi

  require_clean_tree
  PRE_HEAD=$(git rev-parse HEAD)
  rm -f "$VERDICT_FILE"

  echo "[$(date -u)] === CYCLE $cycle: BUILDER PASS ($AGENT_CMD) ===" | tee -a "$LOG_FILE"
  BUILDER_PROMPT="UNATTENDED ZERO-APPROVAL CYCLE $cycle. The user is away traveling and CANNOT approve anything. DO NOT ask for a task, confirmation, or approval. Follow $SKILL_DIR/SKILL.md, $SKILL_DIR/protocols/JUDGMENT.md, and $SKILL_DIR/protocols/RESEARCH.md. If PRODUCT_THESIS.md, STATE.md, or BACKLOG.md is blank or has placeholders, scan this repository immediately and populate them yourself. Pick the highest-impact real improvement for this cycle track (80/20 cadence), implement it, verify in browser using $SKILL_DIR/scripts/audit-system.mjs, create one local commit (do not push), update memory, and exit."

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

  echo "[$(date -u)] === CYCLE $cycle: ADVERSARIAL AUDITOR PASS ($AGENT_CMD) ===" | tee -a "$LOG_FILE"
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
