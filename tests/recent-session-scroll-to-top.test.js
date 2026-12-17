const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(source, /guard recentSessions\.count >= 5 else \{ return nil \}/);
assert.match(source, /return recentSessions\[4\]\.id/);
assert.match(source, /\.frame\(in: \.named\("timerTabList"\)\)/);
assert.match(source, /\.maxY/);
assert.match(source, /viewportHeight: geometry\.size\.height/);
assert.match(source, /let shouldShowButton = bottom < viewportHeight \* 0\.6/);
assert.match(source, /guard shouldShowScrollToTop != shouldShowButton else \{ return \}/);
assert.match(source, /scrollProxy\.scrollTo\("timer-page-top", anchor: \.top\)/);
assert.match(source, /accessibilityLabel\("Scroll to top"\)/);

console.log('Recent session scroll-to-top tests passed.');
