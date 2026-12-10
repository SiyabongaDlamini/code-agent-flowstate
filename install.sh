#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://github.com/SiyabongaDlamini/code-agent-flowstate.git"
BRANCH="master"
MODE="v2"
TARGET_AGENT="all"
CONTROL_DIR="${CONTROL_DIR:-/opt/flowstate-ops}"

for arg in "$@"; do
  case "$arg" in
    --v2) MODE="v2" ;;
    --v3) MODE="v3" ;;
    --claude) TARGET_AGENT="claude" ;;
    --cursor) TARGET_AGENT="cursor" ;;
    --codex) TARGET_AGENT="codex" ;;
    --all) TARGET_AGENT="all" ;;
    --control-dir=*) CONTROL_DIR="${arg#*=}" ;;
    --help|-h)
      echo "Code-Agent FlowState Installer (v3.1.0)"
      echo "Usage: curl -fsSL https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh | bash -s -- [options]"
      echo "Options:"
      echo "  --v2                 Install v2 Craft Engine skill into current repo (default)"
      echo "  --v3                 Install v3 Software Company Control Plane + repo templates"
      echo "  --control-dir=PATH   Control Plane path for v3 (default: /opt/flowstate-ops)"
      echo "  --claude|--cursor|--codex|--all  Target agent skill directories"
      exit 0
      ;;
  esac
done

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

echo "[flowstate] Downloading code-agent-flowstate ($BRANCH)..."
git clone --depth 1 --branch "$BRANCH" --quiet "$REPO_URL" "$TMP_DIR/repo"

ensure_gitignore() {
  touch .gitignore
  local entries=(
    ".agent-memory/runner.log"
    ".agent-memory/runner.lock"
    ".agent-memory/STOP"
    ".agent-memory/screenshots/"
    ".agent-memory/last-audit.json"
    ".agent-memory/audit-verdict.json"
    ".agent-memory/SIGNALS.json"
  )
  if ! grep -Fq "# Code-Agent FlowState runtime files" .gitignore 2>/dev/null; then
    printf "\n# Code-Agent FlowState runtime files\n" >> .gitignore
  fi
  for entry in "${entries[@]}"; do
    if ! grep -Fxq "$entry" .gitignore 2>/dev/null; then
      echo "$entry" >> .gitignore
    fi
  done
  echo "[flowstate] Updated .gitignore with runtime exclusions."
}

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

  mkdir -p .agent-memory public components/flowstate
  for f in STATE.md PRODUCT_THESIS.md BACKLOG.md METRICS.json; do
    if [ ! -f ".agent-memory/$f" ]; then
      cp "$TMP_DIR/repo/v2-craft-engine/templates/$f" ".agent-memory/$f"
    fi
  done
  if [ ! -f "public/agent-feature-status.json" ]; then
    cp "$TMP_DIR/repo/v2-craft-engine/templates/feature-status.json" "public/agent-feature-status.json"
  fi
  cp "$TMP_DIR/repo/ui-components/"* components/flowstate/
  ensure_gitignore

  echo ""
  echo "[flowstate] Version 2 installed."
  echo "Next steps:"
  echo "  1. Fill in .agent-memory/PRODUCT_THESIS.md and commit your baseline."
  echo "  2. Install Playwright: npm install -D playwright && npx playwright install chromium"
  echo "  3. Start loop on a clean git tree: AGENT_CMD=claude ./.claude/skills/code-agent-flowstate/scripts/run-loop.sh"
  echo "  4. Stop cleanly anytime: touch .agent-memory/STOP"
fi

if [ "$MODE" = "v3" ]; then
  if ! mkdir -p "$CONTROL_DIR" 2>/dev/null; then
    echo "[flowstate] Cannot write to $CONTROL_DIR without root permissions."
    echo "[flowstate] Installing to $HOME/.flowstate-ops instead. For true isolation, move to /opt/flowstate-ops owned by root."
    CONTROL_DIR="$HOME/.flowstate-ops"
    mkdir -p "$CONTROL_DIR"
  fi
  cp -R "$TMP_DIR/repo/v3-software-company/control-plane/"* "$CONTROL_DIR/"
  chmod +x "$CONTROL_DIR/scripts/run-company.sh"

  mkdir -p .agent-memory/adrs .agent-memory/archive public .github/workflows .github/flowstate components/flowstate
  cp -rn "$TMP_DIR/repo/v3-software-company/repo-templates/.agent-memory/"* .agent-memory/ 2>/dev/null || true
  cp -n "$TMP_DIR/repo/v3-software-company/repo-templates/public/agent-feature-status.json" public/agent-feature-status.json 2>/dev/null || true
  cp -n "$TMP_DIR/repo/v3-software-company/repo-templates/.github/workflows/autonomous-promote.yml" .github/workflows/autonomous-promote.yml 2>/dev/null || true
  cp "$TMP_DIR/repo/v3-software-company/control-plane/tests/invariants.spec.mjs" .github/flowstate/invariants.spec.mjs
  cp "$TMP_DIR/repo/ui-components/"* components/flowstate/
  ensure_gitignore

  echo ""
  echo "[flowstate] Version 3 installed."
  echo "Control Plane: $CONTROL_DIR"
  echo "CI Invariant Suite: .github/flowstate/invariants.spec.mjs"
  echo "Next steps:"
  echo "  1. For real isolation, own Control Plane by root while running agent as a separate non-root user:"
  echo "     sudo mkdir -p /opt/flowstate-ops && sudo cp -R $CONTROL_DIR/* /opt/flowstate-ops/ && sudo chown -R root:root /opt/flowstate-ops && sudo chmod -R a-w /opt/flowstate-ops"
  echo "  2. Fill in .agent-memory/PRODUCT_THESIS.md, review $CONTROL_DIR/config/policy.json, and commit your baseline."
  echo "  3. Start orchestrator on a clean git tree: CONTROL_DIR=$CONTROL_DIR TARGET_REPO=\$(pwd) $CONTROL_DIR/scripts/run-company.sh"
  echo "  4. Stop cleanly anytime: touch .agent-memory/STOP"
fi
