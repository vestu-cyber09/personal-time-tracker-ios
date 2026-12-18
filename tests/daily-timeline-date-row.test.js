const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const sectionStart = source.indexOf('Section("Daily activity timeline")');
const sectionEnd = source.indexOf(
  '.listSectionBackground(TrackerTheme.surface)',
  sectionStart
);
const sectionSource = source.slice(sectionStart, sectionEnd);

assert.ok(sectionStart >= 0);
assert.ok(sectionEnd > sectionStart);
assert.match(sectionSource, /Text\(TrackerCalendar\.formatDay\(day\.start\)\)/);
assert.doesNotMatch(sectionSource, /Button\s*\{/);
assert.doesNotMatch(sectionSource, /chevron\.right/);
assert.doesNotMatch(sectionSource, /activeSheet\s*=\s*\.day/);

console.log('Daily activity timeline date-row tests passed.');
