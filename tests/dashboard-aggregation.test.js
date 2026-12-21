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
const calculator = between(
  'private enum ProductivityDashboardCalculator {',
  'struct TrackerDashboardView: View {'
);
assert.match(calculator, /for \(index, session\) in request\.sessions\.enumerated\(\)/);
assert.match(calculator, /TrackedTimeClassification\.forCategory\(session\.category\)/);
assert.match(calculator, /TrackerCalendar\.intervals\(/);
assert.match(calculator, /while cursor < interval\.end/);
assert.doesNotMatch(calculator, /for day in days \{\s*let seconds = TrackerCalendar\.seconds/);

const productivityBody = between(
  'var body: some View',
  'private func distributionChart(',
  productivityDashboard
);
assert.match(
  productivityBody,
  /let request = ProductivityDashboardRequest\([\s\S]*let sessions = request\.sessions\s*let days = snapshot\?\.days/
);
assert.doesNotMatch(productivityBody, /makeClassificationTotals\(/);
assert.match(productivityBody, /let distributionDenominator = classificationTotals\.reduce/);
assert.match(productivityBody, /let averageDailyTimeSummary:/);
assert.match(productivityBody, /\.task\(id: request\)\s*\{\s*let worker = Task\.detached/);

console.log('Dashboard aggregation tests passed.');
