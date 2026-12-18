const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'Widget', 'TimeTrackerLiveActivity.swift'),
  'utf8'
);

assert.match(source, /return TimerModeIcon\(mode: mode\)/);
assert.match(source, /static let compactTimeColumnWidth: CGFloat = 44/);
assert.doesNotMatch(source, /Image\(mode == \.stopwatch \? "StopwatchIslandIcon"/);

console.log('Dynamic Island layout tests passed.');
