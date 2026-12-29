const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const timerView = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(
  timerView,
  /componentProportions\(for width: CGFloat\)[\s\S]*width < 360 \? \[0\.35, 0\.30, 0\.35\] : \[0\.35, 0\.30, 0\.35\]/
);
assert.match(
  timerView,
  /unitPositions\(for width: CGFloat\)[\s\S]*numberWidths\[index\] \+ gap/
);
assert.match(timerView, /let units = \["hr", "min", "sec"\]/);

console.log('Duration wheel spacing tests passed.');
