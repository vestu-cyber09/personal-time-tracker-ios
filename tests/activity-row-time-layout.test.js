const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const rowStart = source.indexOf('private func activityRow(');
const rowEnd = source.indexOf('private func activityRecordRow(', rowStart);
const rowSource = source.slice(rowStart, rowEnd);

assert.ok(rowStart >= 0);
assert.ok(rowEnd > rowStart);
assert.match(rowSource, /return HStack\(alignment: \.top, spacing: 12\)/);

const timeColumnStart = rowSource.indexOf('VStack(spacing: 3)');
const activityColumnStart = rowSource.indexOf('VStack(alignment: .leading, spacing: 4)');
const durationPosition = rowSource.indexOf('Text(TrackerCalendar.formatDuration(duration))');

assert.ok(timeColumnStart >= 0);
assert.ok(activityColumnStart > timeColumnStart);
assert.ok(durationPosition > activityColumnStart);
assert.match(rowSource, /TrackerCalendar\.formatClock\(start\)/);
assert.match(rowSource, /TrackerCalendar\.formatClock\(end\)/);
assert.match(rowSource, /TrackerCalendar\.formatActivityTimestamp\(start\)/);
assert.match(rowSource, /TrackerCalendar\.formatActivityTimestamp\(end\)/);

console.log('Activity row time layout tests passed.');
