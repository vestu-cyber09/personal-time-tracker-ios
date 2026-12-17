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

console.log('Session summary layout tests passed.');
