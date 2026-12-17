const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const taskMetricsStart = source.indexOf('Text("Total Task Metrics")');
const taskMetricsSection = source.slice(
  source.lastIndexOf('VStack(alignment: .leading, spacing: 12)', taskMetricsStart),
  source.indexOf('private func metrics(for', taskMetricsStart)
);

assert.ok(taskMetricsStart >= 0);
assert.match(taskMetricsSection, /Divider\(\)[\s\S]*Text\("Total Task Metrics"\)/);
assert.doesNotMatch(taskMetricsSection, /\.background\(/);

const sessionCardStart = source.indexOf('private func sessionCard(');
const sessionCardEnd = source.indexOf('private func summaryDuration', sessionCardStart);
const sessionCardSource = source.slice(sessionCardStart, sessionCardEnd);
const sessionMetricCardStart = source.indexOf('struct SessionMetricCard: View');
const sessionMetricCardEnd = source.indexOf('enum DashboardPeriod', sessionMetricCardStart);
const sessionMetricCardSource = source.slice(sessionMetricCardStart, sessionMetricCardEnd);

assert.ok(sessionCardStart >= 0);
assert.doesNotMatch(sessionCardSource, /\.background\(/);
assert.match(source, /if index < taskSessions\.count - 1 \{\s*Divider\(\)/);
assert.match(sessionMetricCardSource, /\.background\(Color\.secondary\.opacity\(0\.12\), in: RoundedRectangle/);

console.log('Session summary layout tests passed.');
