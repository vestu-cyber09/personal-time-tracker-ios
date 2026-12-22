const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'RecentlyDeletedViews.swift'),
  'utf8'
);

assert.match(source, /title: "Deletions by day"/);
assert.match(source, /TrackerCalendar\.formatDay\(item\.date\)/);
assert.match(source, /item\.count == 1 \? "deletion" : "deletions"/);
assert.match(source, /private var categoryCounts: \[DeletedCategoryCount\]/);
assert.match(source, /Chart\(categoryCounts\)/);
assert.match(source, /TrackerPalette\.categoryColor\(item\.category\)/);
assert.match(source, /Tap a day to see deletions by category\./);
assert.doesNotMatch(source, /summaryRecords|Tap or drag chart bars|RecentlyDeletedSweepOverlay/);

console.log('Recently Deleted daily and category chart tests passed.');
