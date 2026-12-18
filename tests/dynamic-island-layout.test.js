const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'Widget', 'TimeTrackerLiveActivity.swift'),
  'utf8'
);

assert.match(
  source,
  /Image\(mode == \.stopwatch \? "StopwatchIslandIcon" : "TimerIslandIcon"\)/
);
assert.doesNotMatch(source, /return TimerModeIcon\(mode:/);
assert.match(source, /static let compactTimeColumnWidth: CGFloat = 44/);
assert.match(source, /static let compactIconSize: CGFloat = 16/);
assert.match(source, /width: TimerLiveActivityLayout\.compactIconSize/);

console.log('Dynamic Island layout tests passed.');
