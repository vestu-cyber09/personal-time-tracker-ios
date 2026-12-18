const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const dashboardStart = source.indexOf('private struct ProductivityDashboardView: View {');
const dashboardEnd = source.indexOf('private struct ProductivitySessionRecord: Identifiable {');
assert.notEqual(dashboardStart, -1, 'Productivity dashboard should exist.');
assert.notEqual(dashboardEnd, -1, 'Productivity detail views should follow the dashboard.');
const dashboard = source.slice(dashboardStart, dashboardEnd);

function dashboardSection(start, end) {
  const startIndex = dashboard.indexOf(start);
  const endIndex = dashboard.indexOf(end, startIndex);
  assert.notEqual(startIndex, -1, `${start} should be defined.`);
  assert.notEqual(endIndex, -1, `${end} should follow ${start}.`);
  return dashboard.slice(startIndex, endIndex);
}

const categoryTotals = dashboardSection('private var categoryTotals:', 'private var productiveSeconds:');
assert.match(
  categoryTotals,
  /for session in sessions\s+where ActivityClassification\.forCategory\(session\.category\) == \.productive/
);

const distribution = dashboardSection('private var distributionSlices:', 'private var distributionDenominator:');
assert.match(distribution, /ActivityClassification\.productive/);
assert.doesNotMatch(distribution, /Sleep|Unproductive|Personal|Untracked/);

const averages = dashboardSection('private var averageDailyProductiveSummary:', 'var body: some View');
assert.match(averages, /ActivityClassification\.forCategory\(\$0\.category\) == \.productive/);
assert.match(averages, /for day in selectedDays/);
assert.match(averages, /TrackerCalendar\.seconds\(for:/);
assert.doesNotMatch(averages, /\.allCases|sleep|unproductive|personal|untracked/i);
assert.match(dashboard, /Section\("AVERAGE DAILY PRODUCTIVE TIME"\)/);

const distributionRow = dashboardSection('private func distributionRow(', 'private func distributionRowLabel(');
assert.match(distributionRow, /Button\s*\{/);
assert.match(distributionRow, /selectedSliceID = selectedSliceID == item\.id \? nil : item\.id/);
assert.match(distributionRow, /filter: \.classification\(\.productive\)/);

const activityRow = dashboardSection('private func productiveActivityRow(', 'private func categorySeconds(');
assert.match(activityRow, /NavigationLink\s*\{/);
assert.match(activityRow, /filter: \.category\(category\)/);

const averageSection = dashboardSection(
  'Section("AVERAGE DAILY PRODUCTIVE TIME")',
  '.listSectionBackground(TrackerTheme.surface)'
);
assert.match(averageSection, /Button\s*\{/);
assert.doesNotMatch(averageSection, /NavigationLink|chevron\.right/);
assert.match(dashboard, /\.sheet\(isPresented: \$isAverageDetailPresented\)/);
assert.match(dashboard, /AverageDailyProductiveDetailSheet\(/);

const averageSheetStart = source.indexOf('private struct AverageDailyProductiveDetailSheet: View {');
const averageSheetEnd = source.indexOf('private enum ProductivityDetailFilter {', averageSheetStart);
assert.notEqual(averageSheetStart, -1, 'Average detail sheet should exist.');
assert.notEqual(averageSheetEnd, -1, 'Productivity detail filter should follow the average sheet.');
const averageSheet = source.slice(averageSheetStart, averageSheetEnd);
assert.match(averageSheet, /Chart\(categoryAverages\)/);
assert.match(averageSheet, /ForEach\(categoryAverages\)/);

console.log('Productivity dashboard filtering tests passed.');
