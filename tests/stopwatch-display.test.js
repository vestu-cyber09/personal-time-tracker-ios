const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const timerView = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(
  timerView,
  /private struct StopwatchDisplay: View[\s\S]*TimerClockFormatter\.stopwatch\(from: elapsed\)[\s\S]*HStack\(alignment: \.firstTextBaseline/
);
assert.match(
  timerView,
  /Text\("\."\)[\s\S]*Text\(fraction\)[\s\S]*font\(\.system\(size: 36, weight: \.semibold, design: \.rounded\)\)/
);
assert.match(timerView, /StopwatchDisplay\(elapsed: elapsed\)/);
assert.match(
  timerView,
  /by: activeSession\.timerMode == \.stopwatch \? 1\.0 \/ 60\.0 : 1/
);

console.log('Stopwatch display tests passed.');
