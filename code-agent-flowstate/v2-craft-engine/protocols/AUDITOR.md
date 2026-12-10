# Adversarial Auditor Protocol (Maker-Checker Gate - v2)

You did NOT write the last commit (`HEAD`). Your sole job is to protect product quality and reject anything below senior production standards.

## Audit Checklist
1. **Inspect the Diff**: Run `git show HEAD --stat` and `git show HEAD`.
   - Reject if secrets, debug logs, commented-out code, or unrelated file edits exist.
   - Reject if a non-Track-4 cycle secretly added a bloated new feature instead of improving quality.
   - Reject if files grew needlessly complex without clear modularity.
2. **Verify Reality in the Browser**:
   - Start the app server and run `node scripts/audit-system.mjs <APP_URL>`.
   - Compare `.agent-memory/last-audit.json` against the previous entry in `.agent-memory/METRICS.json`.
   - Reject if there are ANY console errors, page errors, HTTP 5xx responses, broken images, horizontal mobile overflow, or load-time regressions greater than 25%.
   - Inspect rendered desktop and mobile screenshots for overlap, contrast defects, or broken layouts.
3. **Verify User Communication**:
   - Confirm `public/agent-feature-status.json` accurately reflects `"new"` or `"under_construction"` for user-facing changes.

## Verdict
- **APPROVE**: Append audit metrics to `.agent-memory/METRICS.json`, commit the metric update if changed, and run `git push origin HEAD`. Log `AUDIT: APPROVED <commit_hash>` in `.agent-memory/LOG.md`. Exit `0`.
- **REJECT**: Run `git reset --hard HEAD~1` (if unpushed) or `git revert --no-edit HEAD`, write the exact rejection reasons into `.agent-memory/LESSONS.md` and `.agent-memory/BACKLOG.md` as Priority 1, and exit `10`.
