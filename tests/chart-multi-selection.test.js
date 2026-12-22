const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'RecentlyDeletedViews.swift'),
  'utf8'
);

assert.doesNotMatch(
  source,
  /selectedDeletedDayKeys|RecentlyDeletedSweepOverlay|selectRange|rangeShouldSelect|LongPressGesture/
);
assert.match(source, /\.zoomableDateChart\([\s\S]*?fullRange: fullRange/);
assert.match(source, /@State private var selectedDayID: String\?/);
assert.match(source, /onTap: selectDay\(at:\)/);
const sharedOverlay = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
assert.doesNotMatch(sharedOverlay, /onDateSweep|onNumericSweep/);
assert.doesNotMatch(sharedOverlay, /LongPressGesture\(minimumDuration: 0\.25\)/);
assert.match(sharedOverlay, /onTap: \(\(Date\) -> Void\)\? = nil/);

console.log('Recently Deleted chart selection tests passed.');
