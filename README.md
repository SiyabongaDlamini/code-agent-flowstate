# Code-Agent FlowState

**[v3.1.0 Latest](https://github.com/SiyabongaDlamini/code-agent-flowstate/releases)** · **[MIT License](LICENSE)** · **Claude Code / Codex CLI / Cursor** · **[Security Policy](SECURITY.md)** · **[Contributing](CONTRIBUTING.md)**

---

**Run coding agents unattended for days without context rot, feature bloat, reward hacking, or broken pushes.**

Code-Agent FlowState is an installable autonomous software engineering skill and production control plane for **Claude Code**, **Codex CLI**, **Cursor**, and Agent Skills-compatible runners. Instead of looping a single prompt until the codebase collapses, FlowState enforces an 80/20 improvement-to-feature cadence, fail-closed Maker-Checker audits, deterministic full-range policy gates, Playwright desktop/mobile invariants, sanitized telemetry ingestion, in-app user status notices, and bounded memory compaction until you trigger `.agent-memory/STOP`.

---

## One-Line Install

**Version 2 (Craft Engine - Single Repo, Fast Start):**
```bash
curl -fsSL https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh | bash
```

**Version 3 (Autonomous Software Company - Control Plane + CI Auto-Rollback):**
```bash
curl -fsSL https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh | bash -s -- --v3
```

Optional flags: `--claude`, `--cursor`, `--codex`, `--all` (default), `--control-dir=/opt/flowstate-ops`.

---

## Architecture (v3.1 Control Plane)

Version 3 physically isolates governance, policies, and invariant tests outside the target repository (`/opt/flowstate-ops`, owned by `root`, read-only to the unprivileged agent user) so the Builder can never weaken its own rules or tests.

```mermaid
flowchart LR
    A[Stage 1: Sanitized Telemetry<br/>Health / Sentry / Trusted GH Issues] --> B[Stage 2: Builder Pass<br/>Fresh Context + 80/20 Cadence]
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

## Security Hardening in v3.1

- **Fail-Closed Verdict File**: `claude -p` and `codex exec` exit `0` on normal replies. The Auditor writes `.agent-memory/audit-verdict.json` (`APPROVE` or `REJECT`), and only the orchestrator runs `git push` or `git reset`. Missing or malformed JSON automatically rejects.
- **Full-Range Policy Gate (`PRE_HEAD..HEAD`)**: Inspects every commit created in a cycle (not just `HEAD~1`), checking both source and destination paths on renames/moves so files cannot be moved out of protected directories.
- **OS-User Isolation Check**: `run-company.sh` verifies that `CONTROL_DIR` is owned by a different OS user than the agent runner (set `STRICT_ISOLATION=true` to hard-fail if they match). Same-user `chmod` alone is not a security boundary.
- **Prompt Injection Defense**: `pull-signals.mjs` strips URLs/control chars and restricts GitHub issues to repository owners, collaborators, or maintainer-labeled issues (`flowstate-approved`) so outsiders cannot steer an unattended agent.
- **Exact Atomic Rollback**: Approved cycles squash into one atomic commit, and GitHub Actions records `BEFORE_SHA` prior to promotion so canary failure restores the entire pre-deploy tree rather than reverting a trailing commit.
- **Clean Tree Protection**: Both runners refuse to start or execute a cycle if uncommitted human work exists in the repository.

---

## The 80/20 Craft Cadence

| Cycle (`mod 5`) | Track | Mandate |
|---|---|---|
| **1** | Reliability and Bug Eradication | Fix live production errors (`SIGNALS.json`), regressions, security gaps, and flaky tests |
| **2** | UX, Design and Flow Friction | Audit desktop and mobile screenshots, reduce clicks, sharpen copy, fix empty/error states |
| **3** | Performance and Architecture | Cut load latency, reduce bundle size, optimize queries, expand test coverage |
| **4** | Deep Research and 1 Strategic Feature | Only permitted if zero P0/P1 issues remain open; requires competitive/telemetry evidence |
| **0** | Simplification and Subtraction | Delete dead code, prune UI clutter, promote mature `"new"` features to `"stable"`, compact memory |

---

## Quick Start

### 1. Run Version 2 (Single Repository)
```bash
npm install -D playwright && npx playwright install chromium
AGENT_CMD=claude ./.claude/skills/code-agent-flowstate/scripts/run-loop.sh
```

### 2. Run Version 3 (Production Control Plane with True Isolation)
```bash
# Install Control Plane under root ownership (cannot be chmod-ed back by the agent user)
sudo chown -R root:root /opt/flowstate-ops
sudo chmod -R a-w /opt/flowstate-ops

# Run as an unprivileged user (without passwordless sudo) on a clean git tree
export CONTROL_DIR=/opt/flowstate-ops
export TARGET_REPO=/srv/repos/my-product
export STRICT_ISOLATION=true
export PROD_HEALTH_URL="https://your-app.com/api/health"
/opt/flowstate-ops/scripts/run-company.sh
```

### 3. Instant Kill Switch
```bash
touch .agent-memory/STOP
```

---

Read [SECURITY.md](SECURITY.md) before running unattended. Contributions are welcome via [CONTRIBUTING.md](CONTRIBUTING.md). Released under the [MIT License](LICENSE).
