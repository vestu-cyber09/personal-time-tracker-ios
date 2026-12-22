const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);

function between(start, end, text = source) {
  const startIndex = text.indexOf(start);
  const endIndex = text.indexOf(end, startIndex);
  assert.notEqual(startIndex, -1, `${start} should exist.`);
  assert.notEqual(endIndex, -1, `${end} should follow ${start}.`);
  return text.slice(startIndex, endIndex);
}

const timeDashboard = between(
  'struct TrackerDashboardView: View {',
  'private struct ProductivityDashboardView: View {'
);
const timeCategoryTotals = between(
  'private var categoryTotals: [CategoryTotal]',
  'private var dailyTotals:',
  timeDashboard
);
assert.match(timeCategoryTotals, /dashboardSnapshot\?\.categoryTotals/);
assert.doesNotMatch(timeCategoryTotals, /for session in/);
assert.doesNotMatch(timeCategoryTotals, /for day in/);
assert.match(timeDashboard, /dashboardAggregation\.load\(dashboardRequest\)/);
assert.match(timeDashboard, /Loading category totals/);
assert.match(timeDashboard, /dashboardSnapshot\?\.sessionsInRange/);
assert.doesNotMatch(timeDashboard, /selectedDays\.contains\s*\{\s*day in/);

const productivityDashboard = between(
  'private struct ProductivityDashboardView: View {',
  'private struct ProductivitySessionRecord: Identifiable {'
);
const calculator = between(
  'private enum ProductivityDashboardCalculator {',
  'struct TrackerDashboardView: View {'
);
assert.match(calculator, /for \(index, session\) in request\.sessions\.enumerated\(\)/);
assert.match(calculator, /TrackedTimeClassification\.forCategory\(session\.category\)/);
assert.match(calculator, /TrackerCalendar\.intervals\(/);
assert.match(calculator, /while cursor < interval\.end/);
assert.match(calculator, /onProgress: @escaping @Sendable/);
assert.match(calculator, /await onProgress\(makeSnapshot/);
assert.match(calculator, /dailyCategorySeconds/);
assert.doesNotMatch(calculator, /for day in days \{\s*let seconds = TrackerCalendar\.seconds/);
assert.match(source, /private final class DashboardAggregationStore: ObservableObject/);
assert.match(source, /cachedSnapshots\.insert\(result, at: 0\)/);

const productivityBody = between(
  'var body: some View',
  'private func distributionChart(',
  productivityDashboard
);
assert.match(
  productivityBody,
  /let request = ProductivityDashboardRequest\([\s\S]*let days = snapshot\?\.days/
);
assert.doesNotMatch(productivityBody, /makeClassificationTotals\(/);
assert.match(productivityBody, /let distributionDenominator = classificationTotals\.reduce/);
assert.match(productivityBody, /let averageDailyTimeSummary:/);
assert.match(productivityBody, /\.task\(id: request\)\s*\{\s*dashboardAggregation\.load\(request\)/);
assert.doesNotMatch(productivityBody, /Task\.detached/);

const sleepDashboard = between(
  'struct SleepTrackerView: View {',
  'private var sleepForm: some View {'
);
assert.match(sleepDashboard, /private var sleepHistoryEntries: \[SleepEntry\]/);
assert.match(sleepDashboard, /\$0\.wakeUp >= firstDay\.start && \$0\.wakeUp < lastDay\.end/);
assert.match(sleepDashboard, /private var sleepLoadKey: String/);
assert.match(
  sleepDashboard,
  /\.task\(id: sleepLoadKey\)\s*\{\s*guard selectedPage == \.sleep else \{ return \}\s*await store\.loadSleepHistoryIfNeeded\(\)\s*\}/
);
assert.match(
  sleepDashboard,
  /if page == \.productivity \{\s*Task \{ await store\.loadTimeHistoryIfNeeded\(\) \}\s*\} else \{\s*Task \{ await store\.loadSleepHistoryIfNeeded\(\) \}\s*\}/
);
assert.doesNotMatch(sleepDashboard, /selectedDays\.contains/);
const sleepLoadTask = sleepDashboard.match(
  /\.task\(id: sleepLoadKey\)\s*\{[\s\S]*?\n\s*\}/
)?.[0] ?? '';
assert.doesNotMatch(sleepLoadTask, /loadTimeHistoryIfNeeded/);

console.log('Dashboard aggregation tests passed.');
