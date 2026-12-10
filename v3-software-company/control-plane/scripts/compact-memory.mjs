import fs from 'node:fs';
import path from 'node:path';

const REPO_DIR = process.env.TARGET_REPO || process.cwd();
const MEM_DIR = path.join(REPO_DIR, '.agent-memory');
const ARCHIVE_DIR = path.join(MEM_DIR, 'archive');
fs.mkdirSync(ARCHIVE_DIR, { recursive: true });

// 1. Archive verified/wontfix issues so active issues.json stays bounded
const issuesPath = path.join(MEM_DIR, 'issues.json');
if (fs.existsSync(issuesPath)) {
  const data = JSON.parse(fs.readFileSync(issuesPath, 'utf8'));
  const active = [];
  const closed = [];
  for (const issue of data.issues || []) {
    if (issue.status === 'verified' || issue.status === 'wontfix') {
      closed.push(issue);
    } else {
      active.push(issue);
    }
  }
  if (closed.length > 0) {
    const stamp = new Date().toISOString().slice(0, 10);
    const archiveFile = path.join(ARCHIVE_DIR, `issues-${stamp}.jsonl`);
    fs.appendFileSync(archiveFile, closed.map((i) => JSON.stringify(i)).join('\n') + '\n');
    data.issues = active;
    fs.writeFileSync(issuesPath, JSON.stringify(data, null, 2));
    console.log(`Archived ${closed.length} closed issues. Active remaining: ${active.length}.`);
  }
}

// 2. Cap METRICS.json history to baseline + last 100 cycles
const metricsPath = path.join(MEM_DIR, 'METRICS.json');
if (fs.existsSync(metricsPath)) {
  const m = JSON.parse(fs.readFileSync(metricsPath, 'utf8'));
  if (Array.isArray(m.history) && m.history.length > 100) {
    const overflow = m.history.slice(0, m.history.length - 100);
    const stamp = new Date().toISOString().slice(0, 10);
    fs.appendFileSync(
      path.join(ARCHIVE_DIR, `metrics-${stamp}.jsonl`),
      overflow.map((entry) => JSON.stringify(entry)).join('\n') + '\n'
    );
    m.history = m.history.slice(-100);
    fs.writeFileSync(metricsPath, JSON.stringify(m, null, 2));
    console.log('Compacted METRICS.json to last 100 cycles.');
  }
}

// 3. Trim LESSONS.md if it exceeds 200 lines
const lessonsPath = path.join(MEM_DIR, 'LESSONS.md');
if (fs.existsSync(lessonsPath)) {
  const lines = fs.readFileSync(lessonsPath, 'utf8').split('\n');
  if (lines.length > 200) {
    const stamp = new Date().toISOString().slice(0, 10);
    fs.writeFileSync(path.join(ARCHIVE_DIR, `LESSONS-${stamp}.md`), lines.slice(0, -120).join('\n'));
    fs.writeFileSync(lessonsPath, '# Active Engineering Lessons (Compacted)\n\n' + lines.slice(-120).join('\n'));
    console.log('Compacted LESSONS.md to latest 120 lines.');
  }
}
