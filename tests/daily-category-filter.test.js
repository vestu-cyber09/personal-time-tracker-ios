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
  /private var selectedCategorySessions: \[TrackedSession\] \{\s*let sessions = dashboardSnapshot\?\.sessionsInRange \?\? \[\]\s*guard let selectedCategoryID else \{ return sessions \}\s*return sessions\.filter \{ \$0\.category == selectedCategoryID \}/
);
assert.match(
  dashboard,
  /private var dailyActivityTotals: \[DayTotal\] \{\s*guard let snapshot = dashboardSnapshot else \{ return \[\] \}\s*guard let selectedCategoryID else \{ return snapshot\.dailyActivityTotals \}\s*return snapshot\.dailyTotalsByCategory\[selectedCategoryID\] \?\? \[\]/
);
assert.match(
  source,
  /\.filter \{ \$0\.key\.caseInsensitiveCompare\("Sleep"\) != \.orderedSame \}[\s\S]*dominantCategory: dominantCategory/
);
assert.match(
  dashboard,
  /DailyTimeChartDetailView\([\s\S]*totals: dailyActivityTotals,[\s\S]*sessions: selectedCategorySessions/
);
const productivityStart = source.indexOf('private struct ProductivityDashboardView: View');
const productivityEnd = source.indexOf('private enum ProductivityDetailFilter', productivityStart);
const productivity = source.slice(productivityStart, productivityEnd);
assert.match(productivity, /Text\("View detailed chart"\)/);
assert.match(
  productivity,
  /DailyTimeChartDetailView\([\s\S]*totals: dailyChartTotals,[\s\S]*sessions: dailyChartSessions,[\s\S]*summaryLabel: "\\\(dailyChartClassification\.rawValue\) time"/
);
assert.match(
  dashboard,
  /Section \{\s*if filteredTimelineSessions\.isEmpty[\s\S]*TrackerSectionHeader\(title: "Daily activity timeline"\)/
);
assert.match(
  dashboard,
  /private var filteredTimelineSessions: \[TrackedSession\] \{\s*filteredSessions\.filter[\s\S]*session\.category == selectedCategoryID/
);
assert.match(
  dashboard,
  /private var averageTrackedSeconds: TimeInterval \{\s*guard !selectedDays\.isEmpty else \{ return 0 \}\s*return totalSeconds \/ Double\(selectedDays\.count\)/
);
assert.match(
  dashboard,
  /metricRow\(\s*"Average tracked time",\s*value: dashboardSnapshot == nil\s*\?\s*"Calculating\.\.\."\s*:\s*TrackerCalendar\.formatDuration\(averageTrackedSeconds\)\s*\)/
);
assert.match(
  dashboard,
  /private func timelineItems\(for day: DateInterval\) -> \[TimelineItem\] \{\s*\(dashboardSnapshot\?\.timelineItemsByDay\[day\.start\] \?\? \[\]\)/
);
assert.match(
  dashboard,
  /\.onChange\(of: selectedCategoryID\) \{ _ in\s*visibleTimelineItemCount = 10\s*cancelTimelineSelection\(\)/
);

const dailyChartStart = source.indexOf('private struct DailyTimeChartView: View');
const dailyChartEnd = source.indexOf('private struct DailyTimeChartDetailView: View');
const dailyChart = source.slice(dailyChartStart, dailyChartEnd);
assert.match(
  dailyChart,
  /barColor[\s\S]*item\.dominantCategory\.map\(TrackerPalette\.categoryColor\)[\s\S]*\?\? TrackerTheme\.accent/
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
