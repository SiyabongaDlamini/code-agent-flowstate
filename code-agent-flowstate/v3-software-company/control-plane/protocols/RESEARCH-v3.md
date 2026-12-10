# Deep Research Protocol (v3)

Run this protocol during Track 4 cycles, when active eligible issues drop below 3, or every 10 cycles to prevent strategic stagnation.

## 4-Step Research Workflow
1. **Cross-Reference Production Reality**: Review `.agent-memory/SIGNALS.json` and `.agent-memory/PRODUCT_THESIS.md` first so research targets real user bottlenecks instead of vanity features.
2. **Best-in-Class Teardown**: Search for the top 3-5 category leaders solving the same core job. Study their activation speed, keyboard/mobile ergonomics, empty states, and self-serve workflows.
3. **Complaint and Friction Mining**: Search developer forums, issue trackers, and product reviews for recurring user complaints about competing products in this category. Turn repeated friction points into concrete, scoped proposals.
4. **Technical Verification**: Confirm current official docs, security advisories, and native browser/framework capabilities before proposing any library or API integration.

## Output Discipline
- Append at most 12 concise bullet points to `.agent-memory/RESEARCH_NOTES.md` with date and source URLs.
- Add only the top 1 to 2 highest-scoring proposals (verified via `JUDGMENT-v3.md`) into `.agent-memory/issues.json` with `status: "open"`, `track: 4`, and `source: "deep-research"`.
