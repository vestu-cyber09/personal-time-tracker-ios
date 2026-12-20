const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const timerSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
const dashboardSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const recentSessionsHeaderStart = timerSource.indexOf('Text("Recent sessions")');
const recentSessionsStart = timerSource.lastIndexOf('Section {', recentSessionsHeaderStart);
const recentSessionsEnd = timerSource.indexOf(
  '.listSectionBackground(TrackerTheme.surface)',
  recentSessionsHeaderStart
);
const recentSessionsSource = timerSource.slice(recentSessionsStart, recentSessionsEnd);

assert.ok(recentSessionsStart >= 0);
assert.ok(recentSessionsHeaderStart > recentSessionsStart);
assert.ok(recentSessionsEnd > recentSessionsStart);
assert.match(
  recentSessionsSource,
  /Text\("Recent sessions"\)\s*\.frame\(maxWidth: \.infinity, alignment: \.leading\)\s*\.background\(TrackerTheme\.surface\)/
);
assert.match(recentSessionsSource, /backgroundColor: TrackerTheme\.surface/);
assert.match(dashboardSource, /backgroundColor: Color = TrackerTheme\.metricCardSurface/);
assert.match(
  dashboardSource,
  /\.background\(\s*backgroundColor,\s*in: RoundedRectangle/
);

console.log('Recent session surface tests passed.');
