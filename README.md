# Code-Agent FlowState

Autonomous software engineering skill and production control plane for coding agents (Claude Code, Codex CLI, Cursor, and Agent Skills-compatible runners).

Code-Agent FlowState turns an unattended coding agent into a disciplined engineering loop that researches improvements, writes code, verifies real browser behavior, audits its own diffs via a separate checker pass, notifies app users of new or in-progress features, pushes to GitHub, and maintains bounded persistent memory across multi-day runs until explicitly stopped.

## Core Design Principles

1. **Improve More, Add Less (80/20 Cadence)**: Out of every 5 cycles, 4 are locked to reliability, UX polish, performance, and code subtraction. Only 1 in 5 cycles may introduce a researched net-new feature, and only if zero critical issues remain open.
2. **Maker-Checker Separation**: Every cycle runs two independent fresh-context agent passes: a Builder pass and an Adversarial Auditor pass with hard revert authority.
3. **Zero Unattended Approvals**: Designed for non-interactive execution (`--dangerously-skip-permissions` or `--full-auto`) with hard circuit breakers, diff budgets, and an instant kill switch (`.agent-memory/STOP`).
4. **Transparent End-User Notices**: Automatically maintains `public/agent-feature-status.json` (`new`, `under_construction`, `stable`) paired with drop-in minimalist UI components.
5. **No Context Rot**: Externalizes all memory into bounded git-tracked state with automated archiving and compaction.

## Repository Structure

```text
code-agent-flowstate/
├── v2-craft-engine/              # Single-repo installable skill (fast start)
│   ├── SKILL.md
│   ├── protocols/                # JUDGMENT.md, RESEARCH.md, AUDITOR.md
│   ├── scripts/                  # run-loop.sh, audit-system.mjs
│   └── templates/                # STATE.md, PRODUCT_THESIS.md, BACKLOG.md, METRICS.json, feature-status.json
├── v3-software-company/          # Production split: Immutable Control Plane + Target Repo templates
│   ├── control-plane/
│   │   ├── config/policy.json    # Protected paths, diff budgets, anti-reward-hacking rules
│   │   ├── protocols/            # SKILL-v3.md, AUDITOR-v3.md, JUDGMENT-v3.md, RESEARCH-v3.md, MIGRATION_SAFETY.md
│   │   ├── scripts/              # run-company.sh, pull-signals.mjs, policy-gate.mjs, compact-memory.mjs
│   │   └── tests/                # invariants.spec.mjs (immutable Playwright E2E suite)
│   └── repo-templates/           # .agent-memory/, public/agent-feature-status.json, GitHub Actions workflow
└── ui-components/                # Drop-in React/TSX and vanilla JS FeatureStatusNotice components
```

## Quick Start: Push to GitHub

```bash
unzip code-agent-flowstate.zip
cd code-agent-flowstate
git init
git add .
git commit -m "init: code-agent-flowstate v2 and v3"
gh repo create code-agent-flowstate --private --source=. --push
```

## Option A: Fast Start (Version 2 - Single Repository)

1. Install Playwright in your target repository:
   ```bash
   npm install -D playwright
   npx playwright install chromium
   ```
2. Copy `v2-craft-engine/` into your coding agent's skill directory (e.g., `.claude/skills/code-agent-flowstate/`).
3. Copy `ui-components/FeatureStatusNotice.tsx` (or `feature-status-widget.js`) into your app layout.
4. Configure Git authentication (`gh auth login` or SSH key) so `git push` runs without prompts.
5. Start the loop inside `tmux` or `screen`:
   ```bash
   AGENT_CMD=claude ./v2-craft-engine/scripts/run-loop.sh
   ```
6. Stop cleanly at any time:
   ```bash
   touch .agent-memory/STOP
   ```

## Option B: Production Setup (Version 3 - Immutable Control Plane)

Version 3 physically separates governance from the target repository so the Builder agent can never weaken its own tests, lint rules, or security checks.

1. Deploy the Control Plane outside the repo and lock it read-only:
   ```bash
   sudo mkdir -p /opt/flowstate-ops
   sudo cp -r v3-software-company/control-plane/* /opt/flowstate-ops/
   sudo chown -R root:root /opt/flowstate-ops
   sudo chmod -R a-w /opt/flowstate-ops
   ```
2. Copy `v3-software-company/repo-templates/.agent-memory`, `public/agent-feature-status.json`, and `.github/workflows/autonomous-promote.yml` into your target product repository.
3. Fill in `.agent-memory/PRODUCT_THESIS.md`, customize `protectedPaths` in `/opt/flowstate-ops/config/policy.json`, and add your app's core user flow to `/opt/flowstate-ops/tests/invariants.spec.mjs`.
4. Export optional read-only telemetry variables and start as a non-root user:
   ```bash
   export CONTROL_DIR=/opt/flowstate-ops
   export TARGET_REPO=/srv/repos/my-product
   export PROD_HEALTH_URL=https://example.com/api/health
   # Optional: SENTRY_AUTH_TOKEN, SENTRY_ORG, SENTRY_PROJECT, GITHUB_TOKEN, GITHUB_REPO, ANALYTICS_SIGNALS_URL, ALERT_WEBHOOK
   /opt/flowstate-ops/scripts/run-company.sh
   ```
5. Trigger the kill switch at any time:
   ```bash
   touch /srv/repos/my-product/.agent-memory/STOP
   ```

## Operational Safeguards

- **Hard Spend Cap**: Set a daily and monthly USD cap in your AI provider billing dashboard before running unattended overnight.
- **Branch Isolation**: Both runners operate on `autonomous/dev` by default. Production promotion in Version 3 runs through GitHub Actions staging invariants and a 5-minute canary health monitor with automatic revert.
- **Supervised Burn-In**: Watch `runner.log` for the first 3 cycles before leaving the system unattended.
