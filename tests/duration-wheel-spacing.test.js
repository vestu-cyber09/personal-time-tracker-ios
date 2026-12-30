const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const timerView = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(
  timerView,
  /componentProportions\(for width: CGFloat\)[\s\S]*\[1\.0 \/ 3, 1\.0 \/ 3, 1\.0 \/ 3\]/
);
assert.match(
  timerView,
  /numberPositions\(for width: CGFloat\)[\s\S]*groupWidth[\s\S]*\(componentWidths\[index\] - groupWidth\) \/ 2/
);
assert.match(
  timerView,
  /unitPositions\(for width: CGFloat\)[\s\S]*numberPositions\[index\][\s\S]*numberWidths\[index\] \+ gap[\s\S]*x: positions\[index\]/
);
assert.match(timerView, /x: numberX/);
assert.match(timerView, /private static let units = \["hr", "min", "sec"\]/);
assert.doesNotMatch(timerView, /bounds\.width \* positions\[index\]/);

console.log('Duration wheel spacing tests passed.');
