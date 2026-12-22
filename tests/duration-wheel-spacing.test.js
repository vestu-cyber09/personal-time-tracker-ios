const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const timerView = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(
  timerView,
  /componentProportions\(for width: CGFloat\)[\s\S]*width < 360 \? \[0\.35, 0\.26, 0\.35\] : \[0\.35, 0\.26, 0\.35\]/
);
assert.match(
  timerView,
  /unitPositionProportions\(for width: CGFloat\)[\s\S]*width < 360 \? \[0\.16, 0\.50, 0\.82\] : \[0\.18, 0\.50, 0\.82\]/
);

console.log('Duration wheel spacing tests passed.');
