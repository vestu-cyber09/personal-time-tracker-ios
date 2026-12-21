const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const headerIndex = source.indexOf('TrackerSectionHeader(title: "Daily activity timeline")');
const sectionStart = source.lastIndexOf('Section {', headerIndex);
const sectionEnd = source.indexOf(
  '.trackerListSectionBackground(TrackerTheme.surface)',
  headerIndex
);
const sectionSource = source.slice(sectionStart, sectionEnd);

assert.ok(sectionStart >= 0);
assert.ok(sectionEnd > sectionStart);
assert.match(sectionSource, /Text\(TrackerCalendar\.formatDay\(section\.day\.start\)\)/);
assert.match(sectionSource, /if timelineMoreItemCount > 0[\s\S]*Button\(action: showMoreTimelineItems\)/);
assert.match(sectionSource, /Text\("Show \\\(timelineMoreItemCount\) more"\)/);
assert.match(sectionSource, /\.id\("time-timeline-show-more"\)/);
assert.doesNotMatch(sectionSource, /chevron\.right/);
assert.doesNotMatch(sectionSource, /activeSheet\s*=\s*\.day/);
assert.match(source, /let shouldLimit = selectedDays\.count > 1/);
assert.match(source, /visibleTimelineItemCount = min\(\s*visibleTimelineItemCount \+ 10,\s*timelineItemCount\s*\)/);
assert.match(source, /timelineItemsByDay: \[Date: \[TimelineItem\]\]/);

console.log('Daily activity timeline date-row tests passed.');
