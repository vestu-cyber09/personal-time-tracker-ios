const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const appSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'PersonalTimeTrackerApp.swift'),
  'utf8'
);
const timerSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
const manualSheetStart = timerSource.indexOf('private struct ManualSessionEntrySheet');
const manualSheetEnd = timerSource.indexOf('private struct AlarmSoundSelectionView', manualSheetStart);
const manualSheet = timerSource.slice(manualSheetStart, manualSheetEnd);
const activityFieldStart = timerSource.indexOf(
  'TextField("What are you doing?", text: $activity, axis: .vertical)'
);
const activityFieldEnd = timerSource.indexOf('.onChange(of: activity)', activityFieldStart);
const activityField = timerSource.slice(activityFieldStart, activityFieldEnd);

assert.doesNotMatch(appSource, /UIVisualEffectView\.appearance\([\s\S]*?\[UITableView\.self\]/);
assert.doesNotMatch(appSource, /visualEffectView\.(?:effect\s*=\s*nil|backgroundColor\s*=\s*surfaceColor)/);
assert.doesNotMatch(activityField, /\.textSelection\(\.enabled\)/);
assert.match(activityField, /\.focused\(\$isActivityFieldFocused\)/);
assert.match(manualSheet, /Section\("Activity"\) \{/);
assert.match(manualSheet, /Section\("When"\) \{/);
assert.doesNotMatch(manualSheet, /TrackerSectionHeader\(title: "(?:Activity|When)"\)/);
assert.match(manualSheet, /Text\("Duration"\)[\s\S]*?\.padding\(\.leading, 16\)/);
assert.match(manualSheet, /endedAt <= Date\(\)/);
assert.doesNotMatch(manualSheet, /The end time must be now or earlier/);

console.log('Session input UI tests passed.');
