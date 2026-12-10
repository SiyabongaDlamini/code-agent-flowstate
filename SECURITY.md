# Security and Unattended Execution Policy

Running coding agents in non-interactive, zero-approval mode requires deterministic boundaries outside the LLM prompt.

## Mandatory Production Safeguards
1. **OS-Level Control Plane Isolation**: In Version 3, keep `CONTROL_DIR` owned by `root` with read-only permissions (`chmod -R a-w /opt/flowstate-ops`) and run the coding agent as an unprivileged user so the Builder can never edit `policy.json`, `policy-gate.mjs`, `invariants.spec.mjs`, or `AUDITOR-v3.md`.
2. **Least-Privilege Credentials**: Supply read-only tokens for telemetry (`SENTRY_AUTH_TOKEN`, analytics) and branch-restricted push permissions (`autonomous/dev`). Never store production root database credentials or payment secret keys on the runner host.
3. **Hard API Spend Caps**: Configure daily and monthly billing limits directly in your model provider dashboard before starting multi-day runs.
4. **Protected Paths and Expand-and-Contract Migrations**: List authentication, billing webhooks, CI workflows, and archived migrations in `config/policy.json` under `protectedPaths`. Destructive SQL (`DROP TABLE`, `DROP COLUMN`, `TRUNCATE`) is blocked deterministically by `policy-gate.mjs`.
5. **Supervised Burn-In**: Observe the first 3 complete cycles in `.agent-memory/runner.log` and test `.agent-memory/STOP` before leaving the loop unattended.

## Reporting a Vulnerability
Open a private security advisory on GitHub or contact the maintainer directly rather than posting exploitable details in public issues.
