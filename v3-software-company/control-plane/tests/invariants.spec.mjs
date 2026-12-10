import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';

const APP_URL = process.argv[2] || process.env.PREVIEW_URL || 'http://localhost:3000';
const REPO_DIR = process.env.TARGET_REPO || process.cwd();
const OUT_DIR = path.join(REPO_DIR, '.agent-memory', 'screenshots');
fs.mkdirSync(OUT_DIR, { recursive: true });

async function loadPlaywright() {
  const targetPkg = path.join(REPO_DIR, 'package.json');
  if (fs.existsSync(targetPkg)) {
    try {
      const req = createRequire(targetPkg);
      return req('playwright');
    } catch {}
  }
  return import('playwright');
}

const { chromium } = await loadPlaywright();
const errors = [];
const metrics = {};

async function runDesktopAndMobileAudit(browser) {
  const viewports = [
    { name: 'desktop', width: 1440, height: 900 },
    { name: 'mobile', width: 390, height: 844 }
  ];

  for (const vp of viewports) {
    const context = await browser.newContext({ viewport: { width: vp.width, height: vp.height } });
    const page = await context.newPage();

    page.on('pageerror', (e) => errors.push(`[${vp.name}] PAGEERROR: ${e.message}`));
    page.on('console', (msg) => {
      if (msg.type() === 'error') errors.push(`[${vp.name}] CONSOLE_ERROR: ${msg.text()}`);
    });
    page.on('response', (res) => {
      if (res.status() >= 500) errors.push(`[${vp.name}] HTTP_${res.status()}: ${res.url()}`);
    });

    const start = Date.now();
    await page.goto(APP_URL, { waitUntil: 'networkidle', timeout: 30000 });
    const loadMs = Date.now() - start;

    await page.screenshot({ path: path.join(OUT_DIR, `${vp.name}.png`), fullPage: true });

    const perfAndDom = await page.evaluate(() => {
      const nav = performance.getEntriesByType('navigation')[0];
      const overflow = document.documentElement.scrollWidth > document.documentElement.clientWidth + 2;
      const brokenImgs = Array.from(document.querySelectorAll('img')).filter(
        (img) => !img.complete || img.naturalWidth === 0
      ).length;
      return {
        domNodes: document.querySelectorAll('*').length,
        textLength: document.body.innerText.trim().length,
        overflow,
        brokenImgs,
        domContentLoadedMs: nav ? Math.round(nav.domContentLoadedEventEnd) : 0
      };
    });

    if (perfAndDom.textLength === 0) errors.push(`[${vp.name}] EMPTY_PAGE`);
    if (perfAndDom.overflow) errors.push(`[${vp.name}] HORIZONTAL_OVERFLOW`);
    if (perfAndDom.brokenImgs > 0) errors.push(`[${vp.name}] BROKEN_IMAGES: ${perfAndDom.brokenImgs}`);

    const statusRes = await page.request.get(`${APP_URL}/agent-feature-status.json`);
    if (statusRes.status() === 200) {
      try {
        const manifest = await statusRes.json();
        if (!Array.isArray(manifest.features)) {
          errors.push(`[${vp.name}] INVALID_FEATURE_MANIFEST: features must be an array`);
        }
      } catch {
        errors.push(`[${vp.name}] INVALID_JSON: agent-feature-status.json`);
      }
    }

    metrics[vp.name] = { loadMs, ...perfAndDom };
    await context.close();
  }
}

async function runCoreBusinessInvariant(browser) {
  const context = await browser.newContext({ viewport: { width: 1440, height: 900 } });
  const page = await context.newPage();

  try {
    await page.goto(APP_URL, { waitUntil: 'networkidle', timeout: 30000 });
    const links = await page.evaluate(() =>
      Array.from(document.querySelectorAll('a[href^="/"]'))
        .map((a) => a.getAttribute('href'))
        .filter((href, idx, arr) => href && arr.indexOf(href) === idx)
        .slice(0, 8)
    );

    for (const href of links) {
      const res = await page.goto(`${APP_URL}${href}`, { waitUntil: 'domcontentloaded', timeout: 15000 });
      if (!res || res.status() >= 400) {
        errors.push(`BROKEN_ROUTE: ${href} returned HTTP ${res ? res.status() : 'null'}`);
      }
    }

    await page.goto(APP_URL, { waitUntil: 'networkidle' });
    await page.reload({ waitUntil: 'networkidle' });
    const postReloadText = await page.evaluate(() => document.body.innerText.trim().length);
    if (postReloadText === 0) {
      errors.push('RELOAD_INVARIANT_FAILED: Blank page after reload');
    }
  } catch (err) {
    errors.push(`INVARIANT_EXCEPTION: ${err.message}`);
  } finally {
    await context.close();
  }
}

const browser = await chromium.launch({ headless: true });
try {
  await runDesktopAndMobileAudit(browser);
  await runCoreBusinessInvariant(browser);
} finally {
  await browser.close();
}

const report = { timestamp: new Date().toISOString(), appUrl: APP_URL, passed: errors.length === 0, errors, metrics };
fs.writeFileSync(path.join(REPO_DIR, '.agent-memory', 'last-audit.json'), JSON.stringify(report, null, 2));

if (!report.passed) {
  console.error('INVARIANT SUITE FAILED:\n- ' + errors.join('\n- '));
  process.exit(1);
}

console.log('INVARIANT SUITE PASSED:', JSON.stringify(metrics));
process.exit(0);
