import { execSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const CONTROL_DIR = process.env.CONTROL_DIR || '/opt/flowstate-ops';
const REPO_DIR = process.env.TARGET_REPO || process.cwd();
const BASE_COMMIT = process.env.BASE_COMMIT || 'HEAD~1';
const policy = JSON.parse(fs.readFileSync(path.join(CONTROL_DIR, 'config', 'policy.json'), 'utf8'));

function git(cmd) {
  return execSync(`git ${cmd}`, { cwd: REPO_DIR, encoding: 'utf8' }).trim();
}

const violations = [];
const range = `${BASE_COMMIT}..HEAD`;

// 1. Check ALL touched paths (both old and new paths on renames/moves) across the entire cycle range
const statusLines = git(`diff --name-status -M ${range}`).split('\n').filter(Boolean);
const touchedPaths = new Set();
for (const line of statusLines) {
  const parts = line.split('\t');
  for (let i = 1; i < parts.length; i++) {
    if (parts[i]) touchedPaths.add(parts[i]);
  }
}

const codeFiles = Array.from(touchedPaths).filter((f) => !f.startsWith('.agent-memory/'));

if (codeFiles.length > policy.budgets.maxChangedFilesPerCycle) {
  violations.push(
    `SCOPE_BUDGET_EXCEEDED: Touched ${codeFiles.length} code files across ${range} (limit: ${policy.budgets.maxChangedFilesPerCycle}).`
  );
}

for (const file of touchedPaths) {
  for (const protectedPrefix of policy.protectedPaths) {
    if (file.startsWith(protectedPrefix)) {
      violations.push(`PROTECTED_PATH_TOUCHED: ${file} matches protected prefix ${protectedPrefix}`);
    }
  }
}

// 2. Inspect EVERY added line across the full cycle commit range
const diffText = git(`diff --unified=0 --no-renames ${range} -- . ":(exclude).agent-memory/*"`);
const addedLines = diffText
  .split('\n')
  .filter((line) => line.startsWith('+') && !line.startsWith('+++'))
  .map((line) => line.slice(1));

if (addedLines.length > policy.budgets.maxLinesAddedPerCycle) {
  violations.push(
    `DIFF_SIZE_EXCEEDED: Added ${addedLines.length} lines across ${range} (limit: ${policy.budgets.maxLinesAddedPerCycle}).`
  );
}

for (const patternStr of policy.forbiddenDiffPatterns) {
  const regex = new RegExp(patternStr, 'i');
  for (const line of addedLines) {
    if (regex.test(line)) {
      violations.push(`FORBIDDEN_PATTERN (${patternStr}): Found in added line -> ${line.slice(0, 120)}`);
      break;
    }
  }
}

for (const secretStr of policy.secretPatterns) {
  const regex = new RegExp(secretStr);
  for (const line of addedLines) {
    if (regex.test(line)) {
      violations.push(`POSSIBLE_SECRET_LEAK: Matched pattern ${secretStr}`);
      break;
    }
  }
}

// 3. Ensure existing test assertions were not net-deleted across the cycle range
const testDiff = git(`diff --unified=0 --no-renames ${range} -- "*test*" "*spec*"`);
const removedAssertions = (testDiff.match(/^-.*\b(expect|assert)\(/gm) || []).length;
const addedAssertions = (testDiff.match(/^\+.*\b(expect|assert)\(/gm) || []).length;
if (removedAssertions > addedAssertions + 2) {
  violations.push(
    `TEST_WEAKENING_DETECTED: Removed ${removedAssertions} assertions while adding only ${addedAssertions}.`
  );
}

if (violations.length > 0) {
  console.error('POLICY GATE REJECTED CYCLE RANGE ' + range + ':\n- ' + violations.join('\n- '));
  process.exit(20);
}

console.log(`POLICY GATE PASSED (${range}): ${codeFiles.length} code files, +${addedLines.length} lines.`);
process.exit(0);
