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
assert.match(timeCategoryTotals, /let sessions = allSessions/);
assert.match(timeCategoryTotals, /for session in sessions/);
assert.match(timeCategoryTotals, /for day in days/);
assert.match(timeCategoryTotals, /TrackerCalendar\.seconds\(for: session, in: day/);
assert.doesNotMatch(timeCategoryTotals, /allSessions\s*\.filter/);

const productivityDashboard = between(
  'private struct ProductivityDashboardView: View {',
  'private struct ProductivitySessionRecord: Identifiable {'
);
const productivityAggregation = between(
  'private func makeClassificationTotals(',
  'var body: some View',
  productivityDashboard
);
assert.match(productivityAggregation, /for session in sessions/);
assert.match(productivityAggregation, /TrackedTimeClassification\.forCategory\(session\.category\)/);
assert.match(productivityAggregation, /for day in days/);
assert.doesNotMatch(productivityAggregation, /allSessions\s*\.filter/);

const productivityBody = between(
  'var body: some View',
  'private func distributionChart(',
  productivityDashboard
);
assert.match(
  productivityBody,
  /let sessions = allSessions\s*let days = selectedDays\s*let classificationTotals = makeClassificationTotals\(/
);
assert.equal((productivityBody.match(/makeClassificationTotals\(/g) || []).length, 1);
assert.match(productivityBody, /let distributionDenominator = classificationTotals\.reduce/);
assert.match(productivityBody, /let averageDailyTimeSummary:/);

console.log('Dashboard aggregation tests passed.');
