const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const dashboardStart = source.indexOf('struct TrackerDashboardView: View');
const dashboard = source.slice(dashboardStart);

assert.ok(dashboardStart >= 0);
assert.match(
  dashboard,
  /private var selectedCategorySessions: \[TrackedSession\] \{\s*guard let selectedCategoryID else \{ return allSessions \}\s*return allSessions\.filter \{ \$0\.category == selectedCategoryID \}/
);
assert.match(
  dashboard,
  /private var dailyActivityTotals: \[DayTotal\] \{\s*let sessions = selectedCategorySessions[\s\S]*TrackerCalendar\.seconds\(for: \$1, in: day, now: now\)/
);
assert.match(
  dashboard,
  /DayTotal\([\s\S]*dominantCategory: dominantActivityCategory\(on: day\)/
);
assert.match(
  dashboard,
  /private func dominantActivityCategory\(on day: DateInterval\) -> String\? \{[\s\S]*caseInsensitiveCompare\("Sleep"\) != \.orderedSame[\s\S]*TrackerCalendar\.seconds\(for: session, in: day, now: now\)[\s\S]*lhs\.seconds > rhs\.seconds[\s\S]*\.first\?\.category/
);
assert.match(
  dashboard,
  /DailyTimeChartDetailView\([\s\S]*totals: dailyActivityTotals,[\s\S]*sessions: selectedCategorySessions/
);
assert.match(
  dashboard,
  /Section\("Daily activity timeline"\) \{\s*if filteredTimelineSessions\.isEmpty/
);
assert.match(
  dashboard,
  /private var filteredTimelineSessions: \[TrackedSession\] \{\s*filteredSessions\.filter[\s\S]*session\.category == selectedCategoryID/
);
assert.match(
  dashboard,
  /private func timelineItems\(for day: DateInterval\) -> \[TimelineItem\] \{\s*filteredTimelineSessions/
);
assert.match(
  dashboard,
  /\.onChange\(of: selectedCategoryID\) \{ _ in\s*cancelTimelineSelection\(\)/
);

const dailyChartStart = source.indexOf('private struct DailyTimeChartView: View');
const dailyChartEnd = source.indexOf('private struct DailyTimeChartDetailView: View');
const dailyChart = source.slice(dailyChartStart, dailyChartEnd);
assert.match(
  dailyChart,
  /item\.dominantCategory\.map\(TrackerPalette\.categoryColor\)[\s\S]*\?\? TrackerTheme\.accent/
);
assert.equal((dailyChart.match(/\.foregroundStyle\(color\)/g) || []).length, 2);

const dailyDetailStart = source.indexOf('private struct DailyTimeChartDetailView: View');
const dailyDetailEnd = source.indexOf('private struct DailyTimeDetailView: View');
const dailyDetail = source.slice(dailyDetailStart, dailyDetailEnd);
assert.match(
  dailyDetail,
  /Text\(TrackerCalendar\.formatDuration\(item\.seconds\)\)[\s\S]*item\.dominantCategory\.map\(TrackerPalette\.categoryColor\)[\s\S]*TrackerTheme\.accent/
);

console.log('Daily category filter tests passed.');
