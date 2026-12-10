#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://github.com/SiyabongaDlamini/code-agent-flowstate.git"
BRANCH="master"
MODE="v2"
TARGET_AGENT="all"
CONTROL_DIR="${CONTROL_DIR:-$HOME/.flowstate-ops}"

for arg in "$@"; do
  case "$arg" in
    --v2) MODE="v2" ;;
    --v3) MODE="v3" ;;
    --claude) TARGET_AGENT="claude" ;;
    --cursor) TARGET_AGENT="cursor" ;;
    --codex) TARGET_AGENT="codex" ;;
    --all) TARGET_AGENT="all" ;;
    --help|-h)
      echo "Code-Agent FlowState Installer"
      echo "Usage: curl -fsSL https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh | bash -s -- [options]"
      echo "Options:"
      echo "  --v2       Install v2 Craft Engine skill into current repo (default)"
      echo "  --v3       Install v3 Software Company Control Plane + repo templates"
      echo "  --claude   Install skill for Claude Code (.claude/skills/)"
      echo "  --cursor   Install skill for Cursor (.cursor/skills/)"
      echo "  --codex    Install skill for Codex (.codex/skills/)"
      echo "  --all      Install skill for Claude Code, Cursor, and Codex (default)"
      exit 0
      ;;
  esac
done

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

echo "[flowstate] Downloading code-agent-flowstate ($BRANCH)..."
git clone --depth 1 --branch "$BRANCH" --quiet "$REPO_URL" "$TMP_DIR/repo"

install_skill_dir() {
  local dest="$1"
  mkdir -p "$dest"
  cp -R "$TMP_DIR/repo/v2-craft-engine/"* "$dest/"
  chmod +x "$dest/scripts/run-loop.sh"
  echo "[flowstate] Installed skill to $dest"
}

if [ "$MODE" = "v2" ]; then
  if [ "$TARGET_AGENT" = "claude" ] || [ "$TARGET_AGENT" = "all" ]; then
    install_skill_dir ".claude/skills/code-agent-flowstate"
  fi
  if [ "$TARGET_AGENT" = "cursor" ] || [ "$TARGET_AGENT" = "all" ]; then
    install_skill_dir ".cursor/skills/code-agent-flowstate"
  fi
  if [ "$TARGET_AGENT" = "codex" ] || [ "$TARGET_AGENT" = "all" ]; then
    install_skill_dir ".codex/skills/code-agent-flowstate"
  fi

  mkdir -p .agent-memory public
  for f in STATE.md PRODUCT_THESIS.md BACKLOG.md METRICS.json; do
    if [ ! -f ".agent-memory/$f" ]; then
      cp "$TMP_DIR/repo/v2-craft-engine/templates/$f" ".agent-memory/$f"
    fi
  done
  if [ ! -f "public/agent-feature-status.json" ]; then
    cp "$TMP_DIR/repo/v2-craft-engine/templates/feature-status.json" "public/agent-feature-status.json"
  fi

  mkdir -p components/flowstate
  cp "$TMP_DIR/repo/ui-components/"* components/flowstate/

  echo ""
  echo "[flowstate] Version 2 installed successfully."
  echo "Next steps:"
  echo "  1. Fill in .agent-memory/PRODUCT_THESIS.md"
  echo "  2. Install Playwright: npm install -D playwright && npx playwright install chromium"
  echo "  3. Start autonomous loop: AGENT_CMD=claude ./.claude/skills/code-agent-flowstate/scripts/run-loop.sh"
  echo "  4. Stop anytime: touch .agent-memory/STOP"
fi

if [ "$MODE" = "v3" ]; then
  mkdir -p "$CONTROL_DIR"
  cp -R "$TMP_DIR/repo/v3-software-company/control-plane/"* "$CONTROL_DIR/"
  chmod +x "$CONTROL_DIR/scripts/run-company.sh"

  mkdir -p .agent-memory/adrs .agent-memory/archive public .github/workflows components/flowstate
  cp -rn "$TMP_DIR/repo/v3-software-company/repo-templates/.agent-memory/"* .agent-memory/ 2>/dev/null || true
  cp -n "$TMP_DIR/repo/v3-software-company/repo-templates/public/agent-feature-status.json" public/agent-feature-status.json 2>/dev/null || true
  cp -n "$TMP_DIR/repo/v3-software-company/repo-templates/.github/workflows/autonomous-promote.yml" .github/workflows/autonomous-promote.yml 2>/dev/null || true
  cp "$TMP_DIR/repo/ui-components/"* components/flowstate/

  echo ""
  echo "[flowstate] Version 3 installed successfully."
  echo "Control Plane location: $CONTROL_DIR"
  echo "Next steps:"
  echo "  1. Lock Control Plane read-only in production: chmod -R a-w $CONTROL_DIR"
  echo "  2. Fill in .agent-memory/PRODUCT_THESIS.md and customize $CONTROL_DIR/config/policy.json"
  echo "  3. Start orchestrator: CONTROL_DIR=$CONTROL_DIR TARGET_REPO=\$(pwd) $CONTROL_DIR/scripts/run-company.sh"
  echo "  4. Stop anytime: touch .agent-memory/STOP"
fi