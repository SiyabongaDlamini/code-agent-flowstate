<p align="center"><img src="assets/banner.svg" alt="Code-Agent FlowState" width="100%" /></p>

<p align="center">
  <a href="[https://github.com/SiyabongaDlamini/code-agent-flowstate/releases](https://github.com/SiyabongaDlamini/code-agent-flowstate/releases)"><img src="[https://img.shields.io/github/v/release/SiyabongaDlamini/code-agent-flowstate?style=flat-square&color=111111&label=Release](https://img.shields.io/github/v/release/SiyabongaDlamini/code-agent-flowstate?style=flat-square&color=111111&label=Release)" alt="Release" /></a>
  <a href="LICENSE"><img src="[https://img.shields.io/badge/License-MIT-111111?style=flat-square](https://img.shields.io/badge/License-MIT-111111?style=flat-square)" alt="License MIT" /></a>
  <a href="#one-line-install"><img src="[https://img.shields.io/badge/Agents-Claude%20Code%20%7C%20Codex%20%7C%20Cursor-111111?style=flat-square](https://img.shields.io/badge/Agents-Claude%20Code%20%7C%20Codex%20%7C%20Cursor-111111?style=flat-square)" alt="Supported Agents" /></a>
  <a href="[https://github.com/SiyabongaDlamini/code-agent-flowstate/stargazers](https://github.com/SiyabongaDlamini/code-agent-flowstate/stargazers)"><img src="[https://img.shields.io/github/stars/SiyabongaDlamini/code-agent-flowstate?style=flat-square&color=111111](https://img.shields.io/github/stars/SiyabongaDlamini/code-agent-flowstate?style=flat-square&color=111111)" alt="GitHub Stars" /></a>
  <a href="SECURITY.md"><img src="[https://img.shields.io/badge/Control%20Plane-Immutable-111111?style=flat-square](https://img.shields.io/badge/Control%20Plane-Immutable-111111?style=flat-square)" alt="Immutable Control Plane" /></a>
</p>

**Run coding agents unattended for days without context rot, feature bloat, reward hacking, or broken pushes.**

Code-Agent FlowState is an installable autonomous software engineering skill and production control plane for **Claude Code**, **Codex CLI**, **Cursor**, and Agent Skills-compatible runners. Instead of looping a single prompt until the codebase collapses, FlowState enforces how high-craft engineering teams operate: an 80/20 improvement-to-feature cadence, independent Maker-Checker audits, deterministic anti-reward-hacking policy gates, Playwright desktop/mobile invariants, live telemetry ingestion, in-app user status notices, and bounded memory compaction until you trigger `.agent-memory/STOP`.

---

## One-Line Install

**Version 2 (Craft Engine - Single Repo, Fast Start):**
```bash
curl -fsSL [https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh](https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh) | bash
```

**Version 3 (Autonomous Software Company - Immutable Control Plane + CI Auto-Rollback):**
```bash
curl -fsSL [https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh](https://raw.githubusercontent.com/SiyabongaDlamini/code-agent-flowstate/master/install.sh) | bash -s -- --v3
```

Optional flags: `--claude`, `--cursor`, `--codex`, or `--all` (default).

---

## Architecture (v3 Control Plane)

Version 3 physically isolates governance, policies, and business invariant tests outside the target repository (`/opt/flowstate-ops`, read-only) so the Builder agent can never weaken its own rules or tests.

```mermaid
flowchart LR
    A[Stage 1: Live Telemetry<br/>Sentry / GitHub / Health / Analytics] --> B[Stage 2: Builder Pass<br/>Fresh Context + 80/20 Cadence]
    B --> C{Stage 3: Policy Gate<br/>Non-LLM Diff Check}
    C -->|Violation| R1[Hard Reset + Log Lesson]
    C -->|Pass| D{Stage 4: Adversarial Auditor<br/>Playwright Invariants + Metrics}
    D -->|Reject| R2[Revert + Promote P1 Fix]
    D -->|Approve| E[Push to autonomous/dev]
    E --> F[GitHub Actions Staging E2E]
    F --> G[Canary Promote + 5m Auto-Rollback]
    G --> H[Stage 5: Memory Compaction]
    H --> A
```

---

## Why Most Unattended Coding Loops Fail

| Failure Mode | Standard Agent Loop | FlowState v2 (Craft Engine) | FlowState v3 (Software Company) |
|---|---|---|---|
| **Feature Bloat** | Adds half-finished features every cycle | Enforced 80/20 cadence (4 quality cycles per 1 feature cycle) | 80/20 cadence + live telemetry evidence gate |
| **Self-Rationalization** | Same context window reviews its own code | Separate fresh-context Adversarial Auditor with revert authority | External read-only Auditor + deterministic non-LLM Policy Gate |
| **Reward Hacking** | Disables lint or skips tests to pass | Auditor diff inspection | Hard blocks `eslint-disable`, `@ts-ignore`, `.skip()`, secret leaks, and deleted assertions |
| **Blind Shipping** | Checks build exit code only | Playwright desktop + mobile DOM, overflow, and console audit | Critical-path business invariant E2E suite + staging deploy + 5-min canary auto-rollback |
| **Memory Rot** | Context degrades after 15-20 cycles | Fresh context per cycle + git-tracked markdown state | Bounded `issues.json` state machine + immutable ADRs + 5-cycle compaction |
| **Database Risk** | `git revert` breaks dropped columns | Isolated `autonomous/dev` branch | Hard blocks `DROP`/`TRUNCATE`; enforces expand-and-contract migrations only |

---

## The 80/20 Craft Cadence

Every 5 cycles follows a strict engineering track:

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
Use `AGENT_CMD=codex` for Codex CLI.

### 2. Run Version 3 (Production Control Plane)
```bash
sudo chmod -R a-w ~/.flowstate-ops
export CONTROL_DIR=~/.flowstate-ops
export TARGET_REPO=$(pwd)
export PROD_HEALTH_URL="https://your-app.com/api/health"
$CONTROL_DIR/scripts/run-company.sh
```

### 3. Notify End Users Automatically
Mount `components/flowstate/FeatureStatusNotice.tsx` (React/TypeScript) or `<script src="/feature-status-widget.js" defer></script>` (vanilla JS). FlowState updates `public/agent-feature-status.json` with `"under_construction"` while iterating, `"new"` once verified, and `"stable"` after 5 clean cycles so old banners disappear automatically.

### 4. Instant Kill Switch
```bash
touch .agent-memory/STOP
```

---

## Repository Layout

```text
code-agent-flowstate/
├── install.sh                    # One-line curl installer for v2 and v3
├── assets/banner.svg             # High-contrast hero banner
├── v2-craft-engine/              # Single-repo installable skill
│   ├── SKILL.md
│   ├── protocols/                # JUDGMENT.md, RESEARCH.md, AUDITOR.md
│   ├── scripts/                  # run-loop.sh, audit-system.mjs
│   └── templates/                # STATE.md, PRODUCT_THESIS.md, BACKLOG.md, METRICS.json
├── v3-software-company/          # Production split: Control Plane + Repo Templates
│   ├── control-plane/            # policy.json, protocols, pull-signals, policy-gate, invariants, compact-memory
│   └── repo-templates/           # .agent-memory/, issues.json, ADRs, autonomous-promote.yml
└── ui-components/                # Minimalist React TSX and vanilla JS FeatureStatusNotice widgets
```

---

## Safety and Contributing

Read [SECURITY.md](SECURITY.md) before running unattended against production repositories. Contributions, telemetry adapters, and invariant templates are welcome via [CONTRIBUTING.md](CONTRIBUTING.md).

Released under the [MIT License](LICENSE).
