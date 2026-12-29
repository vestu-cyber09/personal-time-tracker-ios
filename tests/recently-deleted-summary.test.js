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
assert.match(source, /Tap a day to view its deleted sessions\./);
assert.match(source, /TrackerSectionHeader\(title: "Daily summary"\)/);
assert.match(source, /Text\("Total tracked time"\)/);
assert.match(source, /private var totalDuration: TimeInterval/);
assert.match(source, /Button \{\s*openDayDetail\(for: item\)/);
assert.match(source, /private func openDayDetail\(at date: Date\)/);
assert.match(source, /navigationTitle\(dayGroup\.title\)/);
assert.match(source, /title: "Deleted items"/);
assert.match(source, /private struct RecentlyDeletedTaskDetailView: View/);
assert.doesNotMatch(source, /Text\("Session details"\)/);
assert.match(source, /"Deleted: \\\(formatter\.string\(from: deletedAt\)\) • \\\(timeRange\)"/);
assert.match(source, /SessionMetricCard\(\s*title: "Actual work"/);
assert.match(source, /SessionMetricCard\(\s*title: "Interruption"/);
assert.match(source, /SessionMetricCard\(\s*title: "Total duration"/);
assert.doesNotMatch(source, /Deletions by category/);
assert.doesNotMatch(source, /summaryRecords|Tap or drag chart bars|RecentlyDeletedSweepOverlay/);

console.log('Recently Deleted daily and category chart tests passed.');
