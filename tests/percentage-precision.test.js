const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const timerSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
const percentageFormatters = [...source.matchAll(/String\(format: "([^"]+)"/g)]
  .map(match => match[1]);

assert.equal(percentageFormatters.length, 8);
assert.ok(percentageFormatters.every(format => format.includes('%.2f')));
assert.doesNotMatch(source, /0\.0%|"\.1f/);
assert.match(source, /guard trackedSeconds > 0 else \{ return "0\.00%"/);
assert.match(timerSource, /String\(format: "%.2f%%", progress \* 100\)/);
assert.doesNotMatch(timerSource, /Int\(progress \* 100\)/);

console.log('Percentage precision tests passed.');
