const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const sharedSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'ProgressiveRowAppearance.swift'),
  'utf8'
);
const dashboardStart = source.indexOf('private struct ProductivityDashboardView: View {');
const dashboardEnd = source.indexOf('private struct ProductivitySessionRecord: Identifiable {');
assert.notEqual(dashboardStart, -1, 'Productivity dashboard should exist.');
assert.notEqual(dashboardEnd, -1, 'Productivity detail views should follow the dashboard.');
const dashboard = source.slice(dashboardStart, dashboardEnd);
assert.match(
  dashboard,
  /\.refreshable \{ await store\.synchronize\(\) \}\s*\.scrollContentBackground/
);

const sectionHeaderStart = sharedSource.indexOf('struct TrackerSectionHeader: View {');
const sectionHeaderEnd = sharedSource.indexOf('struct HistoryPageLoadingFooter', sectionHeaderStart);
const sectionHeader = sharedSource.slice(sectionHeaderStart, sectionHeaderEnd);
assert.match(sectionHeader, /\.font\(\.headline\)/);
assert.match(
  sectionHeader,
  /var backgroundColor: Color = TrackerTheme\.surface[\s\S]*?\.background \{\s*backgroundColor\.ignoresSafeArea\(edges: \.horizontal\)\s*\}/
);
assert.match(sectionHeader, /\.listRowBackground\(backgroundColor\)/);
assert.match(sectionHeader, /\.accessibilityAddTraits\(\.isHeader\)/);
assert.match(
  source,
  /func trackerListSectionBackground\(_ color: Color\) -> some View \{\s*listRowBackground\(color\)\s*\.background\(color\)/
);
for (const title of [
  'Summary',
  'Time by category',
  'Daily time',
  'Daily activity timeline',
  'Productivity',
  'AVERAGE DAILY TIME',
  'SLEEP OVERVIEW',
  'SLEEP HISTORY',
  'RECENT SLEEP RECORDS',
  'Daily average',
  'Average by activity'
]) {
  assert.ok(source.includes(`TrackerSectionHeader(title: "${title}")`));
}

for (const title of [
  'Summary',
  'Time by category',
  'Daily time',
  'Daily activity timeline',
  'Productivity',
  'AVERAGE DAILY TIME',
  'SLEEP OVERVIEW',
  'SLEEP HISTORY'
]) {
  assert.doesNotMatch(
    source,
    new RegExp(`\\} header: \\{\\s*TrackerSectionHeader\\(title: "${title}"\\)`)
  );
  assert.match(
    source,
    new RegExp(`Section \\{\\s*TrackerSectionHeader\\(title: "${title}"\\)[\\s\\S]*?\\.listRowSeparator\\(\\.hidden\\)`)
  );
}

function dashboardSection(start, end) {
  const startIndex = dashboard.indexOf(start);
  const endIndex = dashboard.indexOf(end, startIndex);
  assert.notEqual(startIndex, -1, `${start} should be defined.`);
  assert.notEqual(endIndex, -1, `${end} should follow ${start}.`);
  return dashboard.slice(startIndex, endIndex);
}

function dashboardSectionByHeader(title) {
  const header = `TrackerSectionHeader(title: "${title}")`;
  const headerIndex = dashboard.indexOf(header);
  const startIndex = dashboard.lastIndexOf('Section {', headerIndex);
  assert.notEqual(headerIndex, -1, `${header} should be defined.`);
  assert.notEqual(startIndex, -1, `Section for ${header} should be defined.`);
  return dashboard.slice(headerIndex, dashboard.indexOf('\n            }', headerIndex));
}

const calculatorStart = source.indexOf('private enum ProductivityDashboardCalculator {');
const calculatorEnd = source.indexOf('struct TrackerDashboardView: View {', calculatorStart);
assert.notEqual(calculatorStart, -1, 'Productivity calculator should exist.');
assert.notEqual(calculatorEnd, -1, 'Productivity calculator should precede the dashboard.');
const calculator = source.slice(calculatorStart, calculatorEnd);
assert.match(calculator, /for \(index, session\) in request\.sessions\.enumerated\(\)/);
assert.match(
  calculator,
  /TrackerCalendar\.intervals\(\s*for: session,\s*intersecting: fullRange/
);
assert.match(calculator, /while cursor < interval\.end/);
assert.match(calculator, /await Task\.yield\(\)/);
assert.match(calculator, /guard !Task\.isCancelled/);
assert.doesNotMatch(calculator, /for day in days \{\s*let seconds = TrackerCalendar\.seconds/);
assert.match(dashboard, /\.task\(id: request\)\s*\{\s*dashboardAggregation\.load\(request\)/);
assert.match(dashboard, /Loading productivity totals/);
assert.match(dashboard, /Calculating productivity\.\.\./);
assert.match(dashboard, /Preparing daily chart\.\.\./);

const distribution = dashboardSection(
  'let distributionSlices = classificationTotals',
  'let selectedDistributionSlice'
);
assert.match(distribution, /classificationTotals/);
assert.match(distribution, /\$0\.seconds > 0/);
assert.match(distribution, /classification\.rawValue/);
assert.match(distribution, /classification\.color/);

const denominator = dashboardSection(
  'let distributionDenominator = classificationTotals.reduce',
  'let selectedDistributionSlice'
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

const averages = dashboardSection('let averageDailyTimeSummary:', 'let distributionSignature');
assert.match(averages, /guard !days\.isEmpty else \{ return nil \}/);
assert.match(averages, /classificationTotals\.map/);
assert.match(averages, /max\(0, periodSeconds - distributionDenominator\)/);
assert.match(
  dashboard,
  /let productivityPercentage = distributionPercentage\(\s*productiveSeconds,\s*of: distributionDenominator\s*\)/
);
assert.match(dashboard, /TrackerSectionHeader\(title: "AVERAGE DAILY TIME"\)/);
assert.doesNotMatch(dashboard, /AVERAGE DAILY PRODUCTIVE TIME/);

const summarySection = dashboardSectionByHeader("Summary");
assert.match(
  summarySection,
  /metricRow\(\s*"Tracked time",\s*value: snapshot == nil\s*\?\s*"Loading\.\.\."\s*:\s*TrackerCalendar\.formatDuration\(distributionDenominator\)\s*\)/
);
assert.match(
  summarySection,
  /metricRow\(\s*"Average tracked time",\s*value: snapshot == nil\s*\?\s*"Loading\.\.\."\s*:\s*TrackerCalendar\.formatDuration\(averageTrackedSeconds\)\s*\)/
);
assert.match(
  summarySection,
  /metricRow\(\s*"Total time",\s*value: snapshot == nil\s*\?\s*"Loading\.\.\."\s*:\s*TrackerCalendar\.formatDuration\(periodSeconds\)\s*\)/
);
assert.match(dashboard, /let averageTrackedSeconds = days\.isEmpty\s*\?\s*0\s*:\s*distributionDenominator \/ Double\(days\.count\)/);
assert.match(calculator, /case \.custom:\s*total \+ day\.duration/);
assert.match(calculator, /case \.today, \.yesterday, \.week:/);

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
assert.match(activitiesSection, /Button\s*\{/);
assert.match(
  activitiesSection,
  /selectedDetailDestination = \.classification\(\s*classification\.classification,\s*percentageBaseSeconds: classification\.seconds/
);
assert.match(activitiesSection, /Image\(systemName: "chevron\.right"\)/);
assert.doesNotMatch(activitiesSection, /Clear selection/);
assert.doesNotMatch(activitiesSection, /NavigationLink|Form/);

const activityRow = dashboardSection(
  'private func classificationActivityRow(',
  'private func classificationCategoryPercentage('
);
assert.match(activityRow, /Button\s*\{/);
assert.match(
  activityRow,
  /selectedDetailDestination = \.category\(\s*item\.category,\s*percentageBaseSeconds: classificationSeconds/
);
assert.match(activityRow, /isDetailPresented = true/);
assert.doesNotMatch(activityRow, /NavigationLink/);
assert.match(activityRow, /classificationCategoryPercentage/);
assert.match(activityRow, /SubtleNavigationPressStyle/);
assert.match(dashboard, /\.navigationDestination\(isPresented: \$isDetailPresented\)/);
assert.match(dashboard, /filter: selectedDetailDestination\.filter/);
assert.match(dashboard, /\.id\(selectedDetailDestination\.id\)/);

const detailDestination = source.slice(
  source.indexOf('private enum ProductivityDetailDestination {'),
  source.indexOf('private struct ProductivitySessionRecord: Identifiable {')
);
assert.match(detailDestination, /case classification\(/);
assert.match(detailDestination, /case category\(String/);
assert.match(detailDestination, /return \.classification\(classification\)/);
assert.match(detailDestination, /return \.category\(category\)/);

const averageSection = dashboardSectionByHeader("AVERAGE DAILY TIME");
assert.match(averageSection, /Button\s*\{/);
assert.match(averageSection, /ForEach\(TrackedTimeClassification\.allCases, id: \\.self\)/);
assert.match(averageSection, /metricRow\(\s*classification\.rawValue/);
assert.match(averageSection, /metricRow\(\s*"Untracked"/);
assert.match(averageSection, /averageDailyTimeSummary\.dayCount/);
assert.match(averageSection, /presentedSheet = \.average\(\s*classification: classification/);
assert.match(averageSection, /productivityPercentage: productivityPercentage/);
assert.match(averageSection, /classificationTotals\s*\.first \{ \$0\.classification == classification \}\?\s*\.categories/);
assert.doesNotMatch(averageSection, /categoryTotals\s*\.filter/);
assert.match(averageSection, /classification: nil/);
assert.doesNotMatch(averageSection, /NavigationLink|chevron\.right/);
assert.match(dashboard, /\.sheet\(item: \$presentedSheet\)/);
assert.match(dashboard, /AverageDailyTimeDetailSheet\(/);
assert.doesNotMatch(dashboard, /case \.activity\(category:/);

const productivitySection = dashboardSectionByHeader("Productivity");
assert.match(productivitySection, /ForEach\(ProgressiveRowItem\.indexed\(classificationTotals\)\)/);

const dailyChartSection = dashboardSection(
  'if dailyChartTotals.isEmpty',
  'if let averageDailyTimeSummary'
);
assert.match(dailyChartSection, /Text\("View detailed chart"\)/);
assert.doesNotMatch(dailyChartSection, /DailyTimeChartView\(/);
assert.doesNotMatch(dailyChartSection, /onSelectDay:/);
assert.match(
  dashboard,
  /DailyTimeChartDetailView\([\s\S]*totals: dailyChartTotals,[\s\S]*sessions: dailyChartSessions,[\s\S]*summaryLabel: "\\\(dailyChartClassification\.rawValue\) time"/
);
assert.match(dashboard, /selectedClassificationTotal\?\.classification \?\? \.productive/);
assert.match(dashboard, /TrackedTimeClassification\.forCategory\(\$0\.category\) == dailyChartClassification/);
assert.match(calculator, /dailyTotalsByClassification/);
assert.match(calculator, /dominantCategory: dominantCategory/);
assert.doesNotMatch(
  dashboard,
  /selectedProductivityDay|isProductivityDayDetailPresented|selectedProductivityDayClassification|showProductivityDay/
);

const selectedBreakdown = dashboardSection(
  'if let selectedClassificationTotal',
  'TrackerSectionHeader(title: "AVERAGE DAILY TIME")'
);
assert.doesNotMatch(selectedBreakdown, /selectedClassificationTotal\.classification == \.productive/);
assert.match(selectedBreakdown, /classificationActivitiesSection\(selectedClassificationTotal\)/);
assert.match(selectedBreakdown, /Divider\(\)/);

const detailPage = dashboardSection('private func detailPage(', 'private func selectedDistributionDetails(');
assert.match(detailPage, /selectedDays: \[DateInterval\]/);
assert.match(detailPage, /percentageBaseSeconds: percentageBaseSeconds/);

const detailViewStart = source.indexOf('private struct ProductivityDetailView: View {');
const detailViewEnd = source.indexOf('private struct SubtleNavigationPressStyle:', detailViewStart);
assert.notEqual(detailViewStart, -1, 'Productivity detail view should exist.');
assert.notEqual(detailViewEnd, -1, 'Productivity detail view should end before the press style.');
const detailView = source.slice(detailViewStart, detailViewEnd);
assert.match(detailView, /private var classificationCategories:/);
assert.match(detailView, /private var classificationCategoryTotals:/);
assert.match(detailView, /if filter\.isClassification/);
assert.match(detailView, /case \.unproductive:\s*configuredCategories = store\.unproductiveCategories/);
assert.match(detailView, /TrackerSectionHeader\(title: "\\\(title\) breakdown"\)/);
assert.match(detailView, /Chart\(classificationCategoryTotals\)/);
assert.match(detailView, /selectedCategoryID == item\.category \? 1 : 0\.35/);
assert.match(detailView, /proxy\.value\(\s*atY: plotY,\s*as: String\.self/);
assert.match(detailView, /selectedCategoryTotal\.seconds/);
assert.match(detailView, /DailyTimeChartView\(\s*totals: dailyTotals/);
assert.match(detailView, /onSelectDay: showDailyDetail\(for:\)/);
assert.match(detailView, /ForEach\(ProgressiveRowItem\.indexed\(Array\(dailyTotals\.reversed\(\)\)\)\)/);
assert.match(detailView, /private func showDailyDetail\(for date: Date\)/);
assert.match(detailView, /sessions: sessionRecords\.map\(\\\.session\)/);
assert.match(detailView, /summaryLabel: "\\\(title\) time"/);
assert.match(
  detailView,
  /TrackerSectionHeader\(title: "All \\\(title\.lowercased\(\)\) sessions"\)/
);
assert.match(detailView, /\.navigationTitle\(title\)/);
assert.doesNotMatch(detailView, /isProductiveClassification|productiveCategoryTotals/);

const selectedDetails = dashboardSection(
  'private func selectedDistributionDetails(',
  'private func distributionPercentage('
);
assert.match(selectedDetails, /of tracked time/);
assert.match(selectedDetails, /of total time/);
assert.match(
  selectedDetails,
  /distributionPeriodPercentage\(item\.seconds, periodSeconds: periodSeconds\)/
);

const donutChartStart = source.indexOf('private struct DonutDistributionChart: View {');
const donutChartEnd = source.indexOf('private struct TrackerEmptyState:', donutChartStart);
assert.notEqual(donutChartStart, -1, 'Shared category donut chart should exist.');
const donutChart = source.slice(donutChartStart, donutChartEnd);
assert.match(donutChart, /Text\(selectedSlice\.name\)[\s\S]*foregroundStyle\(selectedSlice\.color\)/);

const selectedPeriodPercentage = dashboardSection(
  'private func distributionPeriodPercentage(',
  'private func metricRow('
);
assert.match(selectedPeriodPercentage, /seconds \/ periodSeconds \* 100/);

const averageSheetStart = source.indexOf('private struct AverageDailyTimeDetailSheet: View {');
const averageSheetEnd = source.indexOf('private enum ProductivityDetailFilter {', averageSheetStart);
assert.notEqual(averageSheetStart, -1, 'Average detail sheet should exist.');
assert.notEqual(averageSheetEnd, -1, 'Productivity detail filter should follow the average sheet.');
const averageSheet = source.slice(averageSheetStart, averageSheetEnd);
assert.match(averageSheet, /classification\?\.rawValue \?\? "Untracked"/);
assert.match(averageSheet, /"\\\(classificationName\) time"/);
assert.match(averageSheet, /let productivityPercentage: String/);
assert.match(averageSheet, /metricRow\("Productivity percentage", value: productivityPercentage\)/);
assert.ok(
  averageSheet.indexOf('metricRow("Productivity percentage", value: productivityPercentage)') <
    averageSheet.indexOf('metricRow("Days included", value: "\\(dayCount)")'),
  'Productivity percentage should appear before the days-included metric.'
);
assert.match(averageSheet, /Chart\(categoryAverages\)/);
assert.match(averageSheet, /ForEach\(ProgressiveRowItem\.indexed\(categoryAverages\)\)/);
assert.match(averageSheet, /Untracked time is the part of the selected period/);

const analyticsDashboardStart = source.indexOf('struct SleepTrackerView: View {');
const sleepFormStart = source.indexOf('private var sleepForm: some View {', analyticsDashboardStart);
assert.notEqual(analyticsDashboardStart, -1, 'Analytics dashboard should exist.');
assert.notEqual(sleepFormStart, -1, 'Sleep form should follow the analytics dashboard.');
const analyticsDashboard = source.slice(analyticsDashboardStart, sleepFormStart);
assert.doesNotMatch(analyticsDashboard, /\.refreshable/);
const sleepFormEnd = source.indexOf('private func sleepRecordRow(', sleepFormStart);
assert.notEqual(sleepFormEnd, -1, 'Sleep record rows should follow the sleep form.');
const sleepForm = source.slice(sleepFormStart, sleepFormEnd);
assert.match(
  sleepForm,
  /\.refreshable \{ await store\.synchronize\(\) \}\s*\.scrollContentBackground/
);

console.log('Productivity dashboard filtering tests passed.');
