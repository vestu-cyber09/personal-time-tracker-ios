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
const deletedSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'RecentlyDeletedViews.swift'),
  'utf8'
);
const sharedSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'ProgressiveRowAppearance.swift'),
  'utf8'
);
const recentSessionsHeaderStart = timerSource.indexOf(
  'TrackerSectionHeader(title: "Recent sessions")'
);
const recentSessionsStart = timerSource.lastIndexOf('Section {', recentSessionsHeaderStart);
const recentSessionsEnd = timerSource.indexOf(
  '.trackerListSectionBackground(TrackerTheme.surface)',
  recentSessionsHeaderStart
);
const recentSessionsSource = timerSource.slice(recentSessionsStart, recentSessionsEnd);

assert.ok(recentSessionsStart >= 0);
assert.ok(recentSessionsHeaderStart > recentSessionsStart);
assert.ok(recentSessionsEnd > recentSessionsStart);
assert.match(recentSessionsSource, /TrackerSectionHeader\(title: "Recent sessions"\)/);
assert.match(
  sharedSource,
  /struct TrackerSectionHeader: View[\s\S]*?\.background\(TrackerTheme\.surface\)[\s\S]*?\.listRowBackground\(TrackerTheme\.surface\)/
);
assert.match(
  dashboardSource,
  /func trackerListSectionBackground\(_ color: Color\) -> some View \{\s*if #available\(iOS 17\.0, \*\) \{\s*self\.listSectionBackground\(color\)\s*\} else \{\s*listRowBackground\(color\)\s*\.background\(color\)/
);
assert.match(dashboardSource, /TrackerSectionHeader\(title: "Daily summary"\)/);
assert.match(dashboardSource, /TrackerSectionHeader\(title: "Sleep summary"\)/);
assert.match(deletedSource, /TrackerSectionHeader\(title: "Deleted sessions"\)/);
for (const source of [timerSource, dashboardSource, deletedSource]) {
  assert.doesNotMatch(source, /\bSection\(\s*(?:"|[A-Za-z])/);
}
assert.match(recentSessionsSource, /backgroundColor: TrackerTheme\.surface/);
assert.match(dashboardSource, /backgroundColor: Color = TrackerTheme\.metricCardSurface/);
assert.match(
  dashboardSource,
  /\.background\(\s*backgroundColor,\s*in: RoundedRectangle/
);

console.log('Recent session surface tests passed.');
