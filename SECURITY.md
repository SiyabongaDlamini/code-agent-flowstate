# Security and Unattended Execution Policy (v3.1)

Running coding agents in zero-approval mode requires OS-level and deterministic boundaries outside the LLM.

## Mandatory Production Safeguards
1. **Different-User OS Isolation (Not Same-User chmod)**: A process running with `--dangerously-skip-permissions` as the owner of `~/.flowstate-ops` can undo `chmod`. Place `CONTROL_DIR` at `/opt/flowstate-ops` owned by `root:root` (`chmod -R a-w /opt/flowstate-ops`) or inside a read-only Docker bind mount (`:ro`), and run the coding agent as an unprivileged user without passwordless `sudo`. Set `STRICT_ISOLATION=true` so `run-company.sh` refuses to start otherwise.
2. **Prompt Injection Filtering**: Never feed untrusted public GitHub issue bodies or raw user-controlled strings into an unrestricted agent. `pull-signals.mjs` only ingests issues authored by repo owners/collaborators or carrying the maintainer-only `flowstate-approved` label, and sanitizes all telemetry strings.
3. **Clean Working Tree Requirement**: Run FlowState on a dedicated clone or `git worktree`. Both runners abort immediately if uncommitted human changes exist so `git reset --hard` can never destroy unsaved work.
4. **Least-Privilege Credentials & Spend Caps**: Use read-only telemetry tokens, branch-restricted deploy tokens (`autonomous/dev`), and hard monthly/daily API spend caps in your AI provider dashboard.
5. **Full-Range Policy Gate & Expand-and-Contract DB Safety**: `policy-gate.mjs` inspects the entire `PRE_HEAD..HEAD` commit range (including rename source and destination paths) and blocks protected paths, disabled lint/type checks, deleted assertions, secret patterns, and destructive SQL.

## Reporting a Vulnerability
Open a private GitHub Security Advisory rather than posting exploitable details in public issues.
