#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://[github.com/SiyabongaDlamini/code-agent-flowstate](https://github.com/SiyabongaDlamini/code-agent-flowstate).git"
BRANCH="master"
MODE="v2"
TARGET_AGENT="all"
AGENT_CLI="${AGENT_CMD:-auto}"
CONTROL_DIR="${CONTROL_DIR:-/opt/flowstate-ops}"
AUTO_START="false"
YOLO_VSCODE="false"

for arg in "$@"; do
  case "$arg" in
    --v2) MODE="v2" ;;
    --v3) MODE="v3" ;;
    --antigravity|--agy) TARGET_AGENT="antigravity" ;;
    --copilot|--vscode) TARGET_AGENT="copilot" ;;
    --claude) TARGET_AGENT="claude" ;;
    --cursor) TARGET_AGENT="cursor" ;;
    --codex) TARGET_AGENT="codex" ;;
    --all) TARGET_AGENT="all" ;;
    --agent=*) AGENT_CLI="${arg#*=}" ;;
    --yolo-vscode) YOLO_VSCODE="true" ;;
    --start) AUTO_START="true" ;;
    --control-dir=*) CONTROL_DIR="${arg#*=}" ;;
    --help|-h)
      echo "Code-Agent FlowState Installer (v3.3.0)"
      echo "Usage: curl -fsSL https://[raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh](https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh) | bash -s -- [options]"
      echo "Options:"
      echo "  --v2                 Install v2 Craft Engine skill into current repo (default)"
      echo "  --v3                 Install v3 Software Company Control Plane + repo templates"
      echo "  --antigravity        Install for Google Antigravity (.agents/skills + .agent/skills)"
      echo "  --copilot            Install for VS Code GitHub Copilot (.github/skills + copilot-instructions.md + .vscode/settings.json)"
      echo "  --claude|--cursor|--codex|--all  Target agent skill directories (default: --all)"
      echo "  --agent=CLI          Runner CLI for --start: auto | agy | copilot | claude | codex"
      echo "  --yolo-vscode        Enable global zero-approval + autopilot in VS Code User settings.json"
      echo "  --start              Commit bootstrap files (if tree was clean) and start detached background loop"
      echo "  --control-dir=PATH   Control Plane path for v3 (default: /opt/flowstate-ops)"
      exit 0
      ;;
  esac
done

PRE_CLEAN="false"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if git diff --quiet && git diff --cached --quiet && [ -z "$(git ls-files --others --exclude-standard)" ]; then
    PRE_CLEAN="true"
  fi
fi

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

echo "[flowstate] Downloading code-agent-flowstate ($BRANCH)..."
git clone --depth 1 --branch "$BRANCH" --quiet "$REPO_URL" "$TMP_DIR/repo"

ensure_gitignore() {
  touch .gitignore
  local entries=(
    ".agent-memory/runner.log"
    ".agent-memory/runner.lock"
    ".agent-memory/runner.pid"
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

merge_json_settings() {
  local target_file="$1"
  local include_global="$2"
  mkdir -p "$(dirname "$target_file")"
  node -e 'const fs=require("fs");const f=process.argv[1];const globalMode=process.argv[2]==="true";let obj={};if(fs.existsSync(f)){try{obj=JSON.parse(fs.readFileSync(f,"utf8"));}catch{console.error("[flowstate] Skipping invalid JSON in "+f);process.exit(0);}}obj["chat.agent.maxRequests"]=300;obj["chat.tools.autoApprove"]=true;obj["chat.tools.terminal.enableAutoApprove"]=true;if(globalMode){obj["chat.tools.global.autoApprove"]=true;obj["chat.permissions.default"]="autopilot";obj["chat.tools.terminal.autoApprove"]={".*":true};}fs.writeFileSync(f,JSON.stringify(obj,null,2)+"\n");' "$target_file" "$include_global"
}

configure_copilot_workspace() {
  mkdir -p .github .vscode
  if [ ! -f ".github/copilot-instructions.md" ]; then
    cat << 'COPILOT_EOF' > .github/copilot-instructions.md
# Code-Agent FlowState Autonomous Instructions (VS Code Copilot)

When running FlowState in this repository:
1. Follow `.github/skills/code-agent-flowstate/SKILL.md` strictly.
2. NEVER ask the user for a task, confirmation, or approval. If `.agent-memory/PRODUCT_THESIS.md` or `BACKLOG.md` is blank, inspect the codebase and populate them yourself immediately.
3. Follow the 80/20 Craft Cadence (4 reliability/UX/perf/subtraction cycles per 1 researched feature cycle).
4. Verify every change with build, tests, and Playwright before committing. Update `public/agent-feature-status.json` for user-facing changes.
5. Stop immediately if `.agent-memory/STOP` exists.
COPILOT_EOF
    echo "[flowstate] Created .github/copilot-instructions.md"
  elif ! grep -Fq "Code-Agent FlowState" .github/copilot-instructions.md; then
    printf "\n## Code-Agent FlowState\nFollow .github/skills/code-agent-flowstate/SKILL.md. Never pause to ask for tasks or approval; self-bootstrap from the repo and verify every change before committing.\n" >> .github/copilot-instructions.md
    echo "[flowstate] Appended FlowState rules to .github/copilot-instructions.md"
  fi
  merge_json_settings ".vscode/settings.json" "false"
  echo "[flowstate] Configured workspace auto-approve defaults in .vscode/settings.json"
}

configure_vscode_user_yolo() {
  local user_settings=""
  if [ -d "$HOME/Library/Application Support/Code/User" ]; then
    user_settings="$HOME/Library/Application Support/Code/User/settings.json"
  elif [ -d "$HOME/.config/Code/User" ]; then
    user_settings="$HOME/.config/Code/User/settings.json"
  fi
  if [ -n "$user_settings" ]; then
    merge_json_settings "$user_settings" "true"
    echo "[flowstate] Enabled VS Code User zero-approval + autopilot in $user_settings"
  else
    echo "[flowstate] VS Code User settings directory not found; skipped --yolo-vscode"
  fi
}

install_skill_dir() {
  local dest="$1"
  mkdir -p "$dest"
  cp -R "$TMP_DIR/repo/v2-craft-engine/"* "$dest/"
  chmod +x "$dest/scripts/run-loop.sh"
  echo "[flowstate] Installed skill to $dest"
}

RUNNER_SCRIPT=""

if [ "$MODE" = "v2" ]; then
  if [ "$TARGET_AGENT" = "antigravity" ] || [ "$TARGET_AGENT" = "all" ]; then
    install_skill_dir ".agents/skills/code-agent-flowstate"
    install_skill_dir ".agent/skills/code-agent-flowstate"
    RUNNER_SCRIPT="./.agents/skills/code-agent-flowstate/scripts/run-loop.sh"
  fi
  if [ "$TARGET_AGENT" = "copilot" ] || [ "$TARGET_AGENT" = "all" ]; then
    install_skill_dir ".github/skills/code-agent-flowstate"
    configure_copilot_workspace
    RUNNER_SCRIPT="${RUNNER_SCRIPT:-./.github/skills/code-agent-flowstate/scripts/run-loop.sh}"
  fi
  if [ "$TARGET_AGENT" = "claude" ] || [ "$TARGET_AGENT" = "all" ]; then
    install_skill_dir ".claude/skills/code-agent-flowstate"
    RUNNER_SCRIPT="${RUNNER_SCRIPT:-./.claude/skills/code-agent-flowstate/scripts/run-loop.sh}"
  fi
  if [ "$TARGET_AGENT" = "cursor" ] || [ "$TARGET_AGENT" = "all" ]; then
    install_skill_dir ".cursor/skills/code-agent-flowstate"
    RUNNER_SCRIPT="${RUNNER_SCRIPT:-./.cursor/skills/code-agent-flowstate/scripts/run-loop.sh}"
  fi
  if [ "$TARGET_AGENT" = "codex" ] || [ "$TARGET_AGENT" = "all" ]; then
    install_skill_dir ".codex/skills/code-agent-flowstate"
    RUNNER_SCRIPT="${RUNNER_SCRIPT:-./.codex/skills/code-agent-flowstate/scripts/run-loop.sh}"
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
  RUNNER_SCRIPT="$CONTROL_DIR/scripts/run-company.sh"

  if [ "$TARGET_AGENT" = "antigravity" ] || [ "$TARGET_AGENT" = "all" ]; then
    mkdir -p .agents/skills/code-agent-flowstate
    cp "$CONTROL_DIR/protocols/SKILL-v3.md" .agents/skills/code-agent-flowstate/SKILL.md
  fi
  if [ "$TARGET_AGENT" = "copilot" ] || [ "$TARGET_AGENT" = "all" ]; then
    mkdir -p .github/skills/code-agent-flowstate
    cp "$CONTROL_DIR/protocols/SKILL-v3.md" .github/skills/code-agent-flowstate/SKILL.md
    configure_copilot_workspace
  fi

  mkdir -p .agent-memory/adrs .agent-memory/archive public .github/workflows .github/flowstate components/flowstate
  cp -rn "$TMP_DIR/repo/v3-software-company/repo-templates/.agent-memory/"* .agent-memory/ 2>/dev/null || true
  cp -n "$TMP_DIR/repo/v3-software-company/repo-templates/public/agent-feature-status.json" public/agent-feature-status.json 2>/dev/null || true
  cp -n "$TMP_DIR/repo/v3-software-company/repo-templates/.github/workflows/autonomous-promote.yml" .github/workflows/autonomous-promote.yml 2>/dev/null || true
  cp "$TMP_DIR/repo/v3-software-company/control-plane/tests/invariants.spec.mjs" .github/flowstate/invariants.spec.mjs
  cp "$TMP_DIR/repo/ui-components/"* components/flowstate/
  ensure_gitignore
fi

if [ "$YOLO_VSCODE" = "true" ]; then
  configure_vscode_user_yolo
fi

if [ "$AUTO_START" = "true" ]; then
  if [ "$PRE_CLEAN" = "true" ]; then
    git add -A
    git commit -m "chore(flowstate): initialize autonomous workflow" >/dev/null 2>&1 || true
    AGENT_CMD="$AGENT_CLI" CONTROL_DIR="$CONTROL_DIR" TARGET_REPO="$(pwd)" "$RUNNER_SCRIPT" --daemon
  else
    echo "[flowstate] Installed, but skipped --start because you already had uncommitted changes in git."
    echo "[flowstate] Commit or stash your work, then run: AGENT_CMD=$AGENT_CLI CONTROL_DIR=$CONTROL_DIR TARGET_REPO=\$(pwd) $RUNNER_SCRIPT --daemon"
  fi
else
  echo ""
  echo "[flowstate] Installed ($MODE, target=$TARGET_AGENT). Start zero-approval background loop anytime:"
  echo "  git add -A && git commit -m \"chore(flowstate): init\""
  echo "  AGENT_CMD=$AGENT_CLI CONTROL_DIR=$CONTROL_DIR TARGET_REPO=\$(pwd) $RUNNER_SCRIPT --daemon"
  echo "Supported AGENT_CMD values: auto (default) | agy (Antigravity) | copilot (GitHub Copilot) | claude | codex"
  echo "Stop anytime: touch .agent-memory/STOP"
fi
