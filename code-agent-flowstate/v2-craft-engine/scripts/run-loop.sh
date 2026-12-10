#!/usr/bin/env bash
set -euo pipefail

AGENT_CMD="${AGENT_CMD:-claude}" # claude | codex
BRANCH="${AUTONOMOUS_BRANCH:-autonomous/dev}"
STOP_FILE=".agent-memory/STOP"
LOG_FILE=".agent-memory/runner.log"
SLEEP_SECONDS="${SLEEP_SECONDS:-20}"
MAX_CONSECUTIVE_FAILURES="${MAX_CONSECUTIVE_FAILURES:-5}"
SKILL_DIR="${SKILL_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

mkdir -p .agent-memory
rm -f "$STOP_FILE"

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

failures=0
cycle=1

echo "[$(date -u)] Code-Agent FlowState v2 started on branch $BRANCH." | tee -a "$LOG_FILE"

while true; do
  if [ -f "$STOP_FILE" ]; then
    echo "[$(date -u)] Stop signal detected. Exiting cleanly." | tee -a "$LOG_FILE"
    exit 0
  fi

  echo "[$(date -u)] === CYCLE $cycle: BUILDER PASS ===" | tee -a "$LOG_FILE"
  BUILDER_PROMPT="You are running Cycle $cycle. Follow $SKILL_DIR/SKILL.md, $SKILL_DIR/protocols/JUDGMENT.md, and $SKILL_DIR/protocols/RESEARCH.md. Follow the mandatory 5-cycle cadence (80% improvement, 20% new features). Complete one scoped change, verify in browser using $SKILL_DIR/scripts/audit-system.mjs, commit locally (do not push), update memory, and exit."

  set +e
  run_agent "$BUILDER_PROMPT"
  build_status=$?
  set -e

  if [ -f "$STOP_FILE" ]; then
    echo "[$(date -u)] Stop signal detected after Builder Pass. Exiting." | tee -a "$LOG_FILE"
    exit 0
  fi

  if [ "$build_status" -ne 0 ]; then
    failures=$((failures + 1))
    echo "[$(date -u)] Builder failed (code $build_status, failures $failures/$MAX_CONSECUTIVE_FAILURES)." | tee -a "$LOG_FILE"
    if [ "$failures" -ge "$MAX_CONSECUTIVE_FAILURES" ]; then
      echo "[$(date -u)] Circuit breaker tripped. Stopping loop." | tee -a "$LOG_FILE"
      exit 1
    fi
    sleep $((SLEEP_SECONDS * failures))
    continue
  fi

  echo "[$(date -u)] === CYCLE $cycle: ADVERSARIAL AUDITOR PASS ===" | tee -a "$LOG_FILE"
  AUDITOR_PROMPT="Follow $SKILL_DIR/protocols/AUDITOR.md strictly. Audit the latest commit (HEAD) with zero bias. Verify the diff, run $SKILL_DIR/scripts/audit-system.mjs, compare against .agent-memory/METRICS.json, and either APPROVE and push to origin/$BRANCH or REJECT and revert with documented lessons."

  set +e
  run_agent "$AUDITOR_PROMPT"
  audit_status=$?
  set -e

  if [ "$audit_status" -eq 0 ]; then
    failures=0
    echo "[$(date -u)] Cycle $cycle APPROVED and pushed." | tee -a "$LOG_FILE"
  elif [ "$audit_status" -eq 10 ]; then
    echo "[$(date -u)] Cycle $cycle REJECTED and reverted by Auditor. Lessons logged for next cycle." | tee -a "$LOG_FILE"
    failures=0
  else
    failures=$((failures + 1))
    echo "[$(date -u)] Auditor crashed (code $audit_status, failures $failures/$MAX_CONSECUTIVE_FAILURES)." | tee -a "$LOG_FILE"
    if [ "$failures" -ge "$MAX_CONSECUTIVE_FAILURES" ]; then
      echo "[$(date -u)] Circuit breaker tripped. Stopping loop." | tee -a "$LOG_FILE"
      exit 1
    fi
  fi

  cycle=$((cycle + 1))
  sleep "$SLEEP_SECONDS"
done
