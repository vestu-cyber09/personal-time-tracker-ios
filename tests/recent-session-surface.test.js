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
const recentSessionsTitle = timerSource.indexOf(
  'TrackerSectionHeader(title: "Recent sessions")'
);
const recentSessionsStart = timerSource.lastIndexOf('Section {', recentSessionsTitle);
const recentSessionsEnd = timerSource.indexOf(
  '.trackerListSectionBackground(TrackerTheme.surface)',
  recentSessionsTitle
);
const recentSessionsSource = timerSource.slice(recentSessionsStart, recentSessionsEnd);

assert.ok(recentSessionsStart >= 0);
assert.ok(recentSessionsEnd > recentSessionsStart);
assert.match(
  recentSessionsSource,
  /TrackerSectionHeader\(title: "Recent sessions"\)\s*\.listRowSeparator\(\.hidden\)/
);
assert.doesNotMatch(recentSessionsSource, /\}\s*header\s*:/);
assert.match(
  sharedSource,
  /struct TrackerSectionHeader: View[\s\S]*?var backgroundColor: Color = TrackerTheme\.surface[\s\S]*?\.background \{\s*backgroundColor\.ignoresSafeArea\(edges: \.horizontal\)\s*\}[\s\S]*?\.listRowBackground\(backgroundColor\)/
);
assert.match(
  dashboardSource,
  /func trackerListSectionBackground\(_ color: Color\) -> some View \{\s*listRowBackground\(color\)\s*\.background\(color\)/
);
assert.match(dashboardSource, /TrackerSectionHeader\(title: "SLEEP HISTORY"\)[\s\S]*?\.listRowBackground\(TrackerTheme\.surface\)/);
assert.match(dashboardSource, /TrackerSectionHeader\(title: "RECENT SLEEP RECORDS"\)[\s\S]*?\.listRowBackground\(TrackerTheme\.surface\)/);
assert.match(dashboardSource, /TrackerSectionHeader\(title: "Daily summary"\)/);
assert.match(dashboardSource, /TrackerSectionHeader\(title: "Sleep summary"\)/);
assert.match(
  deletedSource,
  /TrackerSectionHeader\([\s\S]*?title: "Deleted sessions"[\s\S]*?backgroundColor: TrackerTheme\.surface/
);
assert.match(
  deletedSource,
  /title: dayGroup\.title,\s*backgroundColor: TrackerTheme\.surface/
);
assert.match(
  deletedSource,
  /title: "Deletions by day",\s*backgroundColor: TrackerTheme\.surface/
);
assert.match(
  deletedSource,
  /\.scrollContentBackground\(\.hidden\)\s*\.background\(TrackerTheme\.surface\)/
);
for (const source of [timerSource, dashboardSource, deletedSource]) {
  assert.doesNotMatch(source, /\bSection\(\s*(?:"|[A-Za-z])/);
}
assert.match(dashboardSource, /backgroundColor: Color = TrackerTheme\.metricCardSurface/);
assert.match(
  dashboardSource,
  /\.background\(\s*backgroundColor,\s*in: RoundedRectangle/
);

console.log('Recent session surface tests passed.');
