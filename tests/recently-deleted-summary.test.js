const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'RecentlyDeletedViews.swift'),
  'utf8'
);

assert.match(source, /deletedRecords: deletedRecords/);
assert.match(source, /Tap or drag chart bars to see category totals\./);
assert.match(source, /title: selectedDayKeys\.isEmpty\s*\?\s*"Summary"\s*:\s*"Deleted sessions by category"/);
assert.match(source, /private var categoryCounts: \[DeletedCategoryCount\]/);
assert.match(source, /ForEach\(categoryCounts\)/);
assert.match(source, /title: "Deleted sessions by category"/);

console.log('Recently Deleted summary tests passed.');
