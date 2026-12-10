# Contributing to Code-Agent FlowState

Contributions are welcome, especially:
- Read-only telemetry adapters for `pull-signals.mjs` (Datadog, PostHog, Linear, Cloudflare Analytics).
- Stack-specific Playwright invariant templates (Next.js, Django, FastAPI, Rails).
- Additional agent CLI runners in `run-loop.sh` and `run-company.sh`.

## Pull Request Rules
1. Keep changes minimal, modular, and free of third-party bloat.
2. Ensure all shell scripts pass `bash -n <script>` and remain macOS/Linux compatible.
3. Ensure all JSON config files and templates parse cleanly.
4. Update `README.md` if adding flags to `install.sh` or environment variables to the runner.
