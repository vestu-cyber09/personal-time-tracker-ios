const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(
  source,
  /TimelineView\(\s*\.periodic\(\s*from: \.now,\s*by: activeSession\.timerMode == \.stopwatch \? 0\.01 : 1/
);

console.log('Timer UI refresh-rate tests passed.');
