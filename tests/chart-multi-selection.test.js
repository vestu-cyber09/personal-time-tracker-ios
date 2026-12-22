const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'RecentlyDeletedViews.swift'),
  'utf8'
);

assert.match(source, /@State private var selectedDeletedDayKeys = Set<String>\(\)/);
assert.match(source, /RecentlyDeletedSweepOverlay/);
assert.match(source, /LongPressGesture\(minimumDuration: 0\.25\)/);
assert.match(source, /sequenced\(before: DragGesture\(minimumDistance: 0\)\)/);
assert.match(source, /selectRange\(to: nearest\)/);
assert.match(source, /SpatialTapGesture/);
const sharedOverlay = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
assert.match(sharedOverlay, /onDateSweep/);
assert.match(sharedOverlay, /onNumericSweep/);
assert.match(sharedOverlay, /LongPressGesture\(minimumDuration: 0\.25\)/);

console.log('Chart multi-selection tests passed.');
