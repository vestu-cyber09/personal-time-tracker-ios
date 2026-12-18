const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(source, /Text\(title\)[\s\S]*?frame\(maxWidth: \.infinity, minHeight: 44\)/);
assert.doesNotMatch(source, /Image\(systemName: mode == \.stopwatch/);
assert.doesNotMatch(source, /TimerModeIcon\(mode:/);
assert.doesNotMatch(source, /StopwatchIslandIcon|TimerIslandIcon/);

console.log('Mode pill text-only tests passed.');
