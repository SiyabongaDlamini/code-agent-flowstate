# Code-Agent FlowState

**[v3.3.0 Latest](https://[github.com/SiyabongaDlamini/code-agent-flowstate](https://github.com/SiyabongaDlamini/code-agent-flowstate)/releases)** · **[MIT License](LICENSE)** · **Antigravity / VS Code Copilot / Claude Code / Codex / Cursor** · **[Security Policy](SECURITY.md)** · **[Contributing](CONTRIBUTING.md)**

---

**Run coding agents unattended while you travel with zero task prompts, zero approval clicks, and zero repo rot.**

Code-Agent FlowState is a zero-task autonomous engineering skill and hardened production control plane for **Google Antigravity**, **VS Code GitHub Copilot**, **Claude Code**, **Codex CLI**, and **Cursor**. Install once and launch the background daemon: FlowState automatically inspects your repository, writes its own product thesis, executes an 80/20 improvement-to-feature cadence, audits every diff through a fail-closed Maker-Checker gate, verifies desktop/mobile rendering in Playwright, updates end-user in-app feature banners, and pushes continuously until `touch .agent-memory/STOP`.

---

## One-Line Install & Zero-Approval Auto-Start

**Install for ALL Agents (Antigravity + VS Code Copilot + Claude + Codex + Cursor) and Start Immediately:**
```bash
curl -fsSL https://[raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh](https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh) | bash -s -- --start
```

**Google Antigravity Only (`.agents/skills/` + `agy` CLI zero-approval daemon):**
```bash
curl -fsSL https://[raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh](https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh) | bash -s -- --antigravity --agent=agy --start
```

**VS Code GitHub Copilot Only (`.github/skills/` + `copilot-instructions.md` + VS Code YOLO + `copilot` CLI daemon):**
```bash
curl -fsSL https://[raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh](https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh) | bash -s -- --copilot --yolo-vscode --agent=copilot --start
```

**Version 3 Production Control Plane (Immutable Policy Gate + CI Auto-Rollback):**
```bash
curl -fsSL https://[raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh](https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh) | bash -s -- --v3 --start
```

---

## Zero-Approval Runner Matrix

| Platform | Skill Directory Installed | Zero-Approval Unattended Command Used by FlowState |
|---|---|---|
| **Google Antigravity** | `.agents/skills/code-agent-flowstate` and `.agent/skills/code-agent-flowstate` | `agy -p "..." --dangerously-skip-permissions` |
| **VS Code GitHub Copilot** | `.github/skills/code-agent-flowstate` + `.github/copilot-instructions.md` + `.vscode/settings.json` | `COPILOT_ALLOW_ALL=true copilot -p "..." --allow-all --no-ask-user` (plus `--yolo-vscode` sets `chat.tools.global.autoApprove: true` and `chat.permissions.default: "autopilot"` in VS Code User settings) |
| **Claude Code** | `.claude/skills/code-agent-flowstate` | `claude -p "..." --dangerously-skip-permissions` |
| **Codex CLI** | `.codex/skills/code-agent-flowstate` | `codex exec --full-auto "..."` |
| **Cursor** | `.cursor/skills/code-agent-flowstate` | Auto-selects installed CLI (`agy`, `copilot`, `claude`, or `codex`) |

---

## Architecture (v3.3 Control Plane)

```mermaid
flowchart LR
    A[Stage 1: Sanitized Telemetry<br/>Health / Sentry / Trusted GH Issues] --> B[Stage 2: Zero-Task Builder Pass<br/>agy / copilot / claude / codex]
    B --> C{Stage 3: Policy Gate<br/>Full PRE_HEAD..HEAD Diff}
    C -->|Violation| R1[Reset to PRE_HEAD + Log Lesson]
    C -->|Pass| D{Stage 4: Adversarial Auditor<br/>Fail-Closed Verdict JSON}
    D -->|Reject or Missing| R2[Reset to PRE_HEAD + Log Lesson]
    D -->|Approve| E[Squash Atomic Commit + Push]
    E --> F[GitHub Actions Staging / Local E2E]
    F --> G[Canary Promote + Full-Tree Rollback]
    G --> A
```

---

## Watch Live Logs & Stop Anytime

```bash
tail -f .agent-memory/runner.log
touch .agent-memory/STOP
```

Read [SECURITY.md](SECURITY.md) before running unattended. Contributions are welcome via [CONTRIBUTING.md](CONTRIBUTING.md). Released under the [MIT License](LICENSE).
