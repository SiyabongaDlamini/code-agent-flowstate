# Autonomous Product Judgment Rubric (v3 - Evidence-Weighted)

Use this rubric to convert raw telemetry (`SIGNALS.json`), browser audits, and web research into disciplined product decisions.

## 1. Signal Priority Hierarchy
Always resolve higher tiers before touching lower tiers:
1. **Tier 0 (Outage / Data Loss)**: `productionHealth.ok === false`, HTTP 5xx spikes, or broken core invariant journeys. Override current cycle track immediately and fix.
2. **Tier 1 (Live User Pain)**: Recurring Sentry exceptions (`userCount >= 2` or `count >= 5`), high-reaction GitHub bug issues, or severe funnel drop-offs in `analyticsDropoffs`.
3. **Tier 2 (Compounding Craft)**: Performance budget creep, mobile layout friction, accessibility defects, unclear copy, or architectural simplification.
4. **Tier 3 (Strategic Evolution - Track 4 Only)**: Unrequested net-new features validated by research and aligned with `PRODUCT_THESIS.md`.

## 2. The 5-Gate Anti-Bloat Filter (Required for Net-New Features)
A net-new feature may enter `issues.json` ONLY if ALL five gates pass:
1. **Zero Tier 0/1 Debt**: No unresolved critical production errors, failing health checks, or open P0/P1 bugs exist.
2. **Thesis Alignment**: Directly strengthens the 60-second core value loop in `PRODUCT_THESIS.md` and does not violate any Explicit Non-Goal.
3. **External or Telemetry Evidence**: Backed either by live user drop-off/request signals in `SIGNALS.json` OR verified competitive/complaint research in `RESEARCH-v3.md`.
4. **High Leverage Ratio**: Deliverable within `policy.json` diff budgets (`<= 12` files, `<= 600` added lines) or cleanly decomposed into safe, user-facing milestones marked `"under_construction"`.
5. **Zero Protected-Surface Risk**: Does not require unreviewed rewrites of core authentication, billing webhooks, or destructive database migrations.

## 3. Priority Scoring Formula
Score every candidate from 1 to 5:
- **Impact (I)**: Measurable improvement to user outcome, reliability, or retention.
- **Frequency (F)**: Percentage of user sessions touching this path (5 = every visit, 1 = rare edge case).
- **Confidence (C)**: 5 = live production telemetry (`SIGNALS.json`); 4 = reproducible browser audit; 3 = strong competitive research; 1-2 = speculation (reject).
- **Complexity (K)**: 1 = deletes code/simplifies; 2 = small isolated fix; 3 = moderate multi-file change; 4-5 = new subsystem.

```text
Score = (I * F * C) / K
```

## 4. Mandatory Subtraction Triggers (Track 0)
Schedule a subtraction task when any of the following hold:
- Two UI elements or routes compete for the same user intent.
- A dependency can be replaced by built-in platform APIs.
- Desktop or mobile DOM node count increased more than 15% over `METRICS.json` baseline.
- Page load latency increased more than 15% over baseline.
- A feature marked `"new"` has survived 5+ clean cycles and should be promoted to `"stable"` to clear UI badges.
