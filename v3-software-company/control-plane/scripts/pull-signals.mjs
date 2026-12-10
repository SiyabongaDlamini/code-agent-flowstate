import fs from 'node:fs';
import path from 'node:path';

const REPO_DIR = process.env.TARGET_REPO || process.cwd();
const OUT_PATH = path.join(REPO_DIR, '.agent-memory', 'SIGNALS.json');

const signals = {
  collectedAt: new Date().toISOString(),
  productionHealth: null,
  sentryErrors: [],
  githubIssues: [],
  analyticsDropoffs: []
};

async function safeFetchJson(url, headers = {}) {
  const res = await fetch(url, { headers, signal: AbortSignal.timeout(10000) });
  if (!res.ok) throw new Error(`HTTP ${res.status} from ${url}`);
  return res.json();
}

// 1. Live Production Health Probe
if (process.env.PROD_HEALTH_URL) {
  const start = Date.now();
  try {
    const res = await fetch(process.env.PROD_HEALTH_URL, { signal: AbortSignal.timeout(10000) });
    signals.productionHealth = {
      url: process.env.PROD_HEALTH_URL,
      status: res.status,
      ok: res.ok,
      latencyMs: Date.now() - start
    };
  } catch (err) {
    signals.productionHealth = {
      url: process.env.PROD_HEALTH_URL,
      status: 0,
      ok: false,
      error: err.message
    };
  }
}

// 2. Sentry Unresolved Production Exceptions (Read-Only Token)
if (process.env.SENTRY_AUTH_TOKEN && process.env.SENTRY_ORG && process.env.SENTRY_PROJECT) {
  try {
    const url = `https://sentry.io/api/0/projects/${process.env.SENTRY_ORG}/${process.env.SENTRY_PROJECT}/issues/?query=is:unresolved&sort=freq&limit=10`;
    const data = await safeFetchJson(url, {
      Authorization: `Bearer ${process.env.SENTRY_AUTH_TOKEN}`
    });
    signals.sentryErrors = data.map((item) => ({
      id: item.shortId,
      title: item.title,
      culprit: item.culprit,
      count: Number(item.count),
      userCount: item.userCount,
      level: item.level,
      lastSeen: item.lastSeen
    }));
  } catch (err) {
    signals.sentryErrors.push({ error: `Sentry fetch failed: ${err.message}` });
  }
}

// 3. GitHub Open Bug / Feature Issues
if (process.env.GITHUB_TOKEN && process.env.GITHUB_REPO) {
  try {
    const url = `https://api.github.com/repos/${process.env.GITHUB_REPO}/issues?state=open&per_page=15`;
    const data = await safeFetchJson(url, {
      Authorization: `Bearer ${process.env.GITHUB_TOKEN}`,
      Accept: 'application/vnd.github+json'
    });
    signals.githubIssues = data
      .filter((i) => !i.pull_request)
      .map((i) => ({
        number: i.number,
        title: i.title,
        labels: i.labels.map((l) => l.name),
        reactions: i.reactions?.total_count || 0,
        updatedAt: i.updated_at
      }));
  } catch (err) {
    signals.githubIssues.push({ error: `GitHub fetch failed: ${err.message}` });
  }
}

// 4. Optional Analytics Export (PostHog / Custom Endpoint returning JSON drop-offs)
if (process.env.ANALYTICS_SIGNALS_URL && process.env.ANALYTICS_API_KEY) {
  try {
    const data = await safeFetchJson(process.env.ANALYTICS_SIGNALS_URL, {
      Authorization: `Bearer ${process.env.ANALYTICS_API_KEY}`
    });
    signals.analyticsDropoffs = Array.isArray(data) ? data.slice(0, 10) : [];
  } catch (err) {
    signals.analyticsDropoffs.push({ error: `Analytics fetch failed: ${err.message}` });
  }
}

fs.mkdirSync(path.dirname(OUT_PATH), { recursive: true });
fs.writeFileSync(OUT_PATH, JSON.stringify(signals, null, 2));
console.log(`SIGNALS UPDATED: ${OUT_PATH}`);
