const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(
  source,
  /Image\(systemName: mode == \.stopwatch \? "stopwatch" : "timer"\)/
);
assert.doesNotMatch(source, /TimerModeIcon\(mode:/);
assert.doesNotMatch(source, /StopwatchIslandIcon|TimerIslandIcon/);

console.log('Mode pill native icon tests passed.');
