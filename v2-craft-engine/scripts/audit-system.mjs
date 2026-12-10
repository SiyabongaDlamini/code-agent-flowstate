import { chromium } from 'playwright';
import fs from 'node:fs';
import path from 'node:path';

const url = process.argv[2] || 'http://localhost:3000';
const outDir = '.agent-memory/screenshots';
fs.mkdirSync(outDir, { recursive: true });

const report = {
  timestamp: new Date().toISOString(),
  url,
  passed: true,
  errors: [],
  metrics: {}
};

async function auditViewport(browser, name, viewport) {
  const context = await browser.newContext({ viewport });
  const page = await context.newPage();
  const vpErrors = [];

  page.on('pageerror', (err) => vpErrors.push(`[${name}] PAGEERROR: ${err.message}`));
  page.on('console', (msg) => {
    if (msg.type() === 'error') vpErrors.push(`[${name}] CONSOLE_ERROR: ${msg.text()}`);
  });
  page.on('response', (res) => {
    if (res.status() >= 500) vpErrors.push(`[${name}] HTTP_${res.status()}: ${res.url()}`);
  });

  const start = Date.now();
  try {
    await page.goto(url, { waitUntil: 'networkidle', timeout: 30000 });
    await page.waitForTimeout(1000);
    const loadMs = Date.now() - start;

    await page.screenshot({ path: path.join(outDir, `${name}.png`), fullPage: true });

    const domHealth = await page.evaluate(() => {
      const textLen = document.body.innerText.trim().length;
      const domNodes = document.querySelectorAll('*').length;
      const horizontalOverflow =
        document.documentElement.scrollWidth > document.documentElement.clientWidth + 2;
      const brokenImages = Array.from(document.querySelectorAll('img')).filter(
        (img) => !img.complete || img.naturalWidth === 0
      ).length;
      const interactiveCount = document.querySelectorAll(
        'button, a[href], input, select, textarea'
      ).length;

      return { textLen, domNodes, horizontalOverflow, brokenImages, interactiveCount };
    });

    if (domHealth.textLen === 0) vpErrors.push(`[${name}] EMPTY_DOM: No visible text.`);
    if (domHealth.horizontalOverflow) vpErrors.push(`[${name}] LAYOUT_OVERFLOW: Horizontal scroll detected.`);
    if (domHealth.brokenImages > 0) vpErrors.push(`[${name}] BROKEN_IMAGES: ${domHealth.brokenImages} failed.`);

    report.metrics[name] = { loadMs, ...domHealth };
  } catch (err) {
    vpErrors.push(`[${name}] NAVIGATION_FAILED: ${err.message}`);
  } finally {
    await context.close();
  }

  return vpErrors;
}

const browser = await chromium.launch({ headless: true });
try {
  const desktopErrors = await auditViewport(browser, 'desktop', { width: 1440, height: 900 });
  const mobileErrors = await auditViewport(browser, 'mobile', { width: 390, height: 844 });
  report.errors.push(...desktopErrors, ...mobileErrors);
} finally {
  await browser.close();
}

report.passed = report.errors.length === 0;
fs.writeFileSync('.agent-memory/last-audit.json', JSON.stringify(report, null, 2));

if (!report.passed) {
  console.error('SYSTEM AUDIT FAILED:\n' + report.errors.join('\n'));
  process.exit(1);
}

console.log('SYSTEM AUDIT PASSED:', JSON.stringify(report.metrics));
process.exit(0);
