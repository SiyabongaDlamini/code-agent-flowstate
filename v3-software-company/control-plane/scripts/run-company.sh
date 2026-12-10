#!/usr/bin/env bash
set -euo pipefail

CONTROL_DIR="${CONTROL_DIR:-/opt/flowstate-ops}"
TARGET_REPO="${TARGET_REPO:-$(pwd)}"
AGENT_CMD="${AGENT_CMD:-claude}" # claude | codex
BRANCH="${AUTONOMOUS_BRANCH:-autonomous/dev}"
STOP_FILE="$TARGET_REPO/.agent-memory/STOP"
LOCK_FILE="$TARGET_REPO/.agent-memory/runner.lock"
LOG_FILE="$TARGET_REPO/.agent-memory/runner.log"
SLEEP_SECONDS="${SLEEP_SECONDS:-30}"
MAX_CONSECUTIVE_FAILURES="${MAX_CONSECUTIVE_FAILURES:-5}"
ALERT_WEBHOOK="${ALERT_WEBHOOK:-}"

cd "$TARGET_REPO"
mkdir -p .agent-memory/adrs .agent-memory/archive
rm -f "$STOP_FILE"

# Prevent duplicate concurrent runners
exec 200>"$LOCK_FILE"
flock -n 200 || { echo "Another Code-Agent FlowState runner is already active."; exit 1; }

if ! git rev-parse --verify "$BRANCH" >/dev/null 2>&1; then
  git checkout -b "$BRANCH"
else
  git checkout "$BRANCH"
fi

notify_alert() {
  local msg="$1"
  echo "[$(date -u)] ALERT: $msg" | tee -a "$LOG_FILE"
  if [ -n "$ALERT_WEBHOOK" ]; then
    curl -s -X POST -H "Content-Type: application/json"       -d "{\"text\":\"$msg\"}" "$ALERT_WEBHOOK" >/dev/null || true
  fi
}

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

echo "[$(date -u)] Code-Agent FlowState v3 Orchestrator started on $BRANCH." | tee -a "$LOG_FILE"

while true; do
  if [ -f "$STOP_FILE" ]; then
    echo "[$(date -u)] Stop signal detected. Shutting down cleanly." | tee -a "$LOG_FILE"
    exit 0
  fi

  # Stage 1: Pull live production telemetry (read-only)
  echo "[$(date -u)] === CYCLE $cycle: STAGE 1 - TELEMETRY INGESTION ===" | tee -a "$LOG_FILE"
  TARGET_REPO="$TARGET_REPO" node "$CONTROL_DIR/scripts/pull-signals.mjs" 2>&1 | tee -a "$LOG_FILE" || true

  # Stage 2: Builder Pass (fresh context)
  echo "[$(date -u)] === CYCLE $cycle: STAGE 2 - BUILDER PASS ===" | tee -a "$LOG_FILE"
  PRE_HEAD=$(git rev-parse HEAD)
  BUILDER_PROMPT="Cycle $cycle. Read $CONTROL_DIR/protocols/SKILL-v3.md, $CONTROL_DIR/protocols/JUDGMENT-v3.md, $CONTROL_DIR/protocols/RESEARCH-v3.md, and $CONTROL_DIR/protocols/MIGRATION_SAFETY.md. Read .agent-memory/SIGNALS.json and .agent-memory/issues.json. Execute one scoped, verified improvement or researched feature according to the 80/20 5-cycle cadence. Commit locally without pushing and exit."

  set +e
  run_agent "$BUILDER_PROMPT"
  build_status=$?
  set -e

  POST_HEAD=$(git rev-parse HEAD)
  if [ "$build_status" -ne 0 ] || [ "$PRE_HEAD" = "$POST_HEAD" ]; then
    failures=$((failures + 1))
    echo "[$(date -u)] Builder produced no valid commit (status=$build_status, failures=$failures/$MAX_CONSECUTIVE_FAILURES)." | tee -a "$LOG_FILE"
    if [ "$failures" -ge "$MAX_CONSECUTIVE_FAILURES" ]; then
      notify_alert "Code-Agent FlowState v3 circuit breaker tripped after $failures consecutive failures."
      exit 1
    fi
    sleep $((SLEEP_SECONDS * failures))
    continue
  fi

  # Stage 3: Deterministic Policy Gate (non-LLM hard security and anti-hack check)
  echo "[$(date -u)] === CYCLE $cycle: STAGE 3 - DETERMINISTIC POLICY GATE ===" | tee -a "$LOG_FILE"
  set +e
  CONTROL_DIR="$CONTROL_DIR" TARGET_REPO="$TARGET_REPO" node "$CONTROL_DIR/scripts/policy-gate.mjs" 2>&1 | tee -a "$LOG_FILE"
  policy_status=$?
  set -e

  if [ "$policy_status" -ne 0 ]; then
    echo "[$(date -u)] POLICY GATE VIOLATION (code $policy_status). Hard-resetting commit and logging violation." | tee -a "$LOG_FILE"
    git reset --hard "$PRE_HEAD"
    echo "- [$(date -u)] Cycle $cycle rejected by Policy Gate (exit $policy_status). Review policy.json limits and forbidden patterns." >> .agent-memory/LESSONS.md
    failures=$((failures + 1))
    sleep "$SLEEP_SECONDS"
    continue
  fi

  # Stage 4: Adversarial Auditor Pass (fresh context, external immutable rubric)
  echo "[$(date -u)] === CYCLE $cycle: STAGE 4 - ADVERSARIAL AUDITOR ===" | tee -a "$LOG_FILE"
  AUDITOR_PROMPT="Read $CONTROL_DIR/protocols/AUDITOR-v3.md and $CONTROL_DIR/protocols/MIGRATION_SAFETY.md strictly. Inspect git show HEAD, start the app locally, run $CONTROL_DIR/tests/invariants.spec.mjs against the local URL, compare against .agent-memory/METRICS.json, and either APPROVE and push to origin/$BRANCH (exit 0) or REJECT and reset to $PRE_HEAD with documented lessons (exit 10)."

  set +e
  run_agent "$AUDITOR_PROMPT"
  audit_status=$?
  set -e

  if [ "$audit_status" -eq 0 ]; then
    failures=0
    echo "[$(date -u)] Cycle $cycle APPROVED and pushed to origin/$BRANCH (CI staging pipeline triggered)." | tee -a "$LOG_FILE"
  elif [ "$audit_status" -eq 10 ]; then
    failures=0
    echo "[$(date -u)] Cycle $cycle REJECTED and rolled back by Auditor. Lessons recorded." | tee -a "$LOG_FILE"
  else
    failures=$((failures + 1))
    notify_alert "Code-Agent FlowState v3 Auditor error on cycle $cycle (exit $audit_status)."
    if [ "$failures" -ge "$MAX_CONSECUTIVE_FAILURES" ]; then
      notify_alert "Code-Agent FlowState v3 halted by circuit breaker."
      exit 1
    fi
  fi

  # Stage 5: Memory Compaction every 5 cycles
  if [ $((cycle % 5)) -eq 0 ]; then
    echo "[$(date -u)] === CYCLE $cycle: STAGE 5 - MEMORY COMPACTION ===" | tee -a "$LOG_FILE"
    TARGET_REPO="$TARGET_REPO" node "$CONTROL_DIR/scripts/compact-memory.mjs" 2>&1 | tee -a "$LOG_FILE" || true
  fi

  cycle=$((cycle + 1))
  sleep "$SLEEP_SECONDS"
done
