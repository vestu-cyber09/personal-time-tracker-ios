const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(source, /guard recentSessions\.count >= 3 else \{ return nil \}/);
assert.match(source, /return recentSessions\[2\]\.id/);
assert.match(source, /\.frame\(in: \.named\("timerTabList"\)\)/);
assert.match(source, /\.maxY/);
assert.match(source, /viewportHeight: geometry\.size\.height/);
assert.match(source, /let shouldShowButton = bottom < viewportHeight \* 0\.6/);
assert.match(source, /guard shouldShowScrollToTop != shouldShowButton else \{ return \}/);
assert.match(source, /scrollProxy\.scrollTo\("timer-page-top", anchor: \.top\)/);
assert.match(source, /accessibilityLabel\("Scroll to top"\)/);
assert.match(source, /thirdSessionBottom/);
assert.match(source, /frame\(width: 42, height: 42\)/);
assert.match(source, /Circle\(\)\.fill\(\.ultraThinMaterial\)/);
assert.match(source, /Circle\(\)\.fill\(TrackerTheme\.accent\.opacity\(0\.72\)\)/);

console.log('Recent session scroll-to-top tests passed.');
