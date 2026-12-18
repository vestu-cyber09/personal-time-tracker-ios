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
const productivityCategoryTotals = between(
  'private var categoryTotals: [CategoryTotal]',
  'private var productiveSeconds:',
  productivityDashboard
);
assert.match(productivityCategoryTotals, /for session in sessions/);
assert.match(
  productivityCategoryTotals,
  /ActivityClassification\.forCategory\(session\.category\) == \.productive/
);
assert.match(productivityCategoryTotals, /for day in days/);
assert.doesNotMatch(productivityCategoryTotals, /allSessions\s*\.filter/);

const categorySeconds = between(
  'private func categorySeconds(',
  'private func detailPage(',
  productivityDashboard
);
assert.match(categorySeconds, /in totals: \[CategoryTotal\]/);
assert.doesNotMatch(categorySeconds, /allSessions|TrackerCalendar\.seconds/);

console.log('Dashboard aggregation tests passed.');
