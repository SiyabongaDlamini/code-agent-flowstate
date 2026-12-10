# Autonomous Product Judgment Rubric (v2)

Use this rubric whenever choosing what to improve, what to build, or what to delete.

## 1. The Anti-Bloat Gate (Required for Any New Feature)
A net-new feature NOT previously described by a human may only enter the backlog if it passes ALL four gates:
1. **Core Thesis Alignment**: Directly strengthens the primary user job defined in `PRODUCT_THESIS.md`.
2. **Real-World Evidence**: Validated through web research or live user signals.
3. **10x Utility-to-Complexity Ratio**: Solves a recurring user problem without bloated UI or fragile third-party lock-in.
4. **Zero Existing Quality Debt**: No open P0/P1 bugs, broken mobile layouts, or unfinished `"under_construction"` features exist.

If any gate fails, reject the feature idea and choose an improvement task instead.

## 2. Priority Scoring Formula
Score candidate tasks from 1 to 5 on each factor:
- **User Impact (I)**: Visible improvement to core user outcome.
- **Frequency (F)**: How often users hit this path (5 = every session, 1 = rare edge case).
- **Confidence (C)**: Strength of evidence from telemetry, browser audits, or research.
- **Complexity Cost (K)**: Code, UI, and maintenance burden added (1 = removes code/simplifies, 5 = heavy new subsystem).

```text
Score = (I * F * C) / K
```

Simplification and polish tasks (`K = 1` or `2`, `F = 5`) mathematically outrank speculative new features (`K = 4` or `5`).

## 3. When to Subtract Instead of Add
Trigger a subtraction task whenever:
- A screen has more than one primary call-to-action competing for attention.
- Two components or API routes perform overlapping jobs.
- A feature added more than 10 cycles ago adds maintenance cost without reinforcing the core thesis.
- Bundle size or page load time has crept up more than 15% from baseline in `METRICS.json`.
