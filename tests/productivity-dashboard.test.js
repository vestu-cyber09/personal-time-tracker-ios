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

const classificationTotals = dashboardSection(
  'private var classificationTotals:',
  'private var distributionSlices:'
);
assert.match(classificationTotals, /for session in allSessions/);
assert.match(classificationTotals, /TrackedTimeClassification\.forCategory\(session\.category\)/);
assert.match(classificationTotals, /for day in selectedDays/);
assert.match(classificationTotals, /TrackedTimeClassification\.allCases\.map/);

const distribution = dashboardSection(
  'private var distributionSlices:',
  'private var distributionDenominator:'
);
assert.match(distribution, /classificationTotals/);
assert.match(distribution, /\$0\.seconds > 0/);
assert.match(distribution, /classification\.rawValue/);
assert.match(distribution, /classification\.color/);

const denominator = dashboardSection(
  'private var distributionDenominator:',
  'private var selectedDistributionSlice:'
);
assert.match(denominator, /classificationTotals\.reduce/);

const trackedTimeClassification = source.slice(
  source.indexOf('private enum TrackedTimeClassification:'),
  source.indexOf('private enum ProductivityDashboardSheet:')
);
assert.match(trackedTimeClassification, /case sleep = "Sleep"/);
assert.match(trackedTimeClassification, /case productive = "Productive"/);
assert.match(trackedTimeClassification, /case unproductive = "Unproductive"/);
assert.match(trackedTimeClassification, /case personal = "Personal"/);

const averages = dashboardSection('private var averageDailyProductiveSummary:', 'var body: some View');
assert.match(averages, /ActivityClassification\.forCategory\(\$0\.category\) == \.productive/);
assert.match(averages, /for day in selectedDays/);
assert.match(averages, /TrackerCalendar\.seconds\(for:/);
assert.doesNotMatch(averages, /\.allCases|sleep|unproductive|personal|untracked/i);
assert.match(dashboard, /Section\("AVERAGE DAILY TIME"\)/);
assert.doesNotMatch(dashboard, /AVERAGE DAILY PRODUCTIVE TIME/);

const summarySection = dashboardSection('Section("Summary")', 'Section("Productivity")');
assert.match(
  summarySection,
  /metricRow\(\s*"Tracked time",\s*value: TrackerCalendar\.formatDuration\(distributionDenominator\)\s*\)/
);
assert.match(
  summarySection,
  /metricRow\(\s*"Total time",\s*value: TrackerCalendar\.formatDuration\(periodSeconds\)\s*\)/
);
const periodSeconds = dashboardSection('private var periodSeconds:', 'private var classificationTotals:');
assert.match(periodSeconds, /case \.custom:[\s\S]*selectedDays\.reduce\(0\) \{ \$0 \+ \$1\.duration \}/);
assert.match(periodSeconds, /case \.today, \.yesterday, \.week:/);

const distributionRow = dashboardSection('private func distributionRow(', 'private func distributionRowLabel(');
assert.match(distributionRow, /Button\s*\{/);
assert.match(distributionRow, /guard item\.seconds > 0 else \{ return \}/);
assert.match(distributionRow, /selectedSliceID = selectedSliceID == item\.id \? nil : item\.id/);
assert.doesNotMatch(distributionRow, /NavigationLink/);

const activitiesSection = dashboardSection(
  'private func classificationActivitiesSection(',
  'private func classificationActivityRow('
);
assert.match(activitiesSection, /Text\("\\\(classification\.classification\.rawValue\.uppercased\(\)\) ACTIVITIES"\)/);
assert.match(activitiesSection, /classificationActivityRow\(/);
assert.match(activitiesSection, /Button\("Clear selection"\)/);
assert.doesNotMatch(activitiesSection, /NavigationLink|Form/);

const activityRow = dashboardSection(
  'private func classificationActivityRow(',
  'private func classificationCategoryPercentage('
);
assert.match(activityRow, /NavigationLink\s*\{/);
assert.match(activityRow, /detailPage\(\s*title: item\.category,\s*filter: \.category\(item\.category\)/);
assert.match(activityRow, /percentageBaseSeconds: classificationSeconds/);
assert.match(activityRow, /classificationCategoryPercentage/);
assert.match(activityRow, /SubtleNavigationPressStyle/);

const averageSection = dashboardSection(
  'Section("AVERAGE DAILY TIME")',
  '.listSectionBackground(TrackerTheme.surface)'
);
assert.match(averageSection, /Button\s*\{/);
assert.doesNotMatch(averageSection, /NavigationLink|chevron\.right/);
assert.match(dashboard, /\.sheet\(item: \$presentedSheet\)/);
assert.match(dashboard, /AverageDailyProductiveDetailSheet\(/);
assert.doesNotMatch(dashboard, /case \.activity\(category:/);

const productivitySection = dashboardSection(
  'Section("Productivity")',
  'Section("AVERAGE DAILY TIME")'
);
assert.match(productivitySection, /ForEach\(classificationTotals\)/);

const selectedBreakdown = dashboardSection(
  'if let selectedClassificationTotal',
  'Section("AVERAGE DAILY TIME")'
);
assert.doesNotMatch(selectedBreakdown, /selectedClassificationTotal\.classification == \.productive/);
assert.match(selectedBreakdown, /classificationActivitiesSection\(selectedClassificationTotal\)/);
assert.match(selectedBreakdown, /Divider\(\)/);

const detailPage = dashboardSection('private func detailPage(', 'private func selectedDistributionDetails(');
assert.match(detailPage, /percentageBaseSeconds: percentageBaseSeconds \?\? productiveSeconds/);

const detailViewStart = source.indexOf('private struct ProductivityDetailView: View {');
const detailViewEnd = source.indexOf('private func metricRow(', detailViewStart);
assert.notEqual(detailViewStart, -1, 'Productivity detail view should exist.');
assert.notEqual(detailViewEnd, -1, 'Detail metric row should follow the detail view.');
const detailView = source.slice(detailViewStart, detailViewEnd);
assert.match(detailView, /private var classificationCategories:/);
assert.match(detailView, /private var classificationCategoryTotals:/);
assert.match(detailView, /if filter\.isClassification/);
assert.match(detailView, /Section\("\\\(title\) breakdown"\)/);
assert.match(detailView, /Chart\(classificationCategoryTotals\)/);
assert.match(detailView, /Chart\(dailyTotals\)/);
assert.match(detailView, /Section\("All \\\(title\.lowercased\(\)\) sessions"\)/);
assert.match(detailView, /\.navigationTitle\(title\)/);
assert.doesNotMatch(detailView, /isProductiveClassification|productiveCategoryTotals/);

const selectedDetails = dashboardSection(
  'private func selectedDistributionDetails(',
  'private func distributionPercentage('
);
assert.match(selectedDetails, /of tracked time/);
assert.match(selectedDetails, /of total time/);
assert.match(selectedDetails, /distributionPeriodPercentage\(item\.seconds\)/);

const selectedPeriodPercentage = dashboardSection(
  'private func distributionPeriodPercentage(',
  'private func metricRow('
);
assert.match(selectedPeriodPercentage, /seconds \/ periodSeconds \* 100/);

const averageSheetStart = source.indexOf('private struct AverageDailyProductiveDetailSheet: View {');
const averageSheetEnd = source.indexOf('private enum ProductivityDetailFilter {', averageSheetStart);
assert.notEqual(averageSheetStart, -1, 'Average detail sheet should exist.');
assert.notEqual(averageSheetEnd, -1, 'Productivity detail filter should follow the average sheet.');
const averageSheet = source.slice(averageSheetStart, averageSheetEnd);
assert.match(averageSheet, /Chart\(categoryAverages\)/);
assert.match(averageSheet, /ForEach\(categoryAverages\)/);

console.log('Productivity dashboard filtering tests passed.');
