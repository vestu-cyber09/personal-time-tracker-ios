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
assert.match(taskMetricsSection, /if let taskEstimatedWork/);
assert.match(source, /let taskEstimateDifference = estimateDifference\(\s*for: taskSessions,\s*at: context\.date\s*\)/);
assert.match(taskMetricsSection, /Time over estimate/);
assert.match(taskMetricsSection, /Time under estimate/);
assert.match(taskMetricsSection, /backgroundColor: metricCardBackground/);
const taskEstimateRowStart = taskMetricsSection.indexOf('if let taskEstimateDifference');
const taskMetricsGridStart = taskMetricsSection.indexOf('LazyVGrid(columns: columns, spacing: 10)');
assert.ok(taskEstimateRowStart > taskMetricsGridStart);
assert.doesNotMatch(
  taskMetricsSection.slice(taskMetricsGridStart, taskEstimateRowStart),
  /differenceTitle|differenceValue/
);
assert.match(taskMetricsSection.slice(taskEstimateRowStart), /HStack\s*\{/);
assert.match(taskMetricsSection.slice(taskEstimateRowStart), /Text\(differenceTitle\)/);
assert.match(taskMetricsSection.slice(taskEstimateRowStart), /Text\(differenceValue\)/);

const sessionCardStart = source.indexOf('private func sessionCard(');
const sessionCardEnd = source.indexOf('private func summaryDuration', sessionCardStart);
const sessionCardSource = source.slice(sessionCardStart, sessionCardEnd);
assert.match(source, /@ScaledMetric\(relativeTo: \.subheadline\)\s+private var sessionTitleFontSize = 18/);
assert.match(
  sessionCardSource,
  /\.font\(\.system\(size: sessionTitleFontSize, weight: \.semibold\)\)/
);
assert.match(sessionCardSource, /if session\.endedAt != nil \{\s*Button/);
assert.match(source, /TimerView\.DurationWheel\([\s\S]*maximumDurationSeconds: maximumDurationSeconds/);
assert.match(source, /store\.updateSessionInterruption\(\s*session,\s*seconds: selectedDurationSeconds/);
const sessionMetricCardStart = source.indexOf('struct SessionMetricCard: View');
const sessionMetricCardEnd = source.indexOf('enum DashboardPeriod', sessionMetricCardStart);
const sessionMetricCardSource = source.slice(sessionMetricCardStart, sessionMetricCardEnd);
const themeSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'Shared', 'TrackerTheme.swift'),
  'utf8'
);
const estimateDifferenceStart = source.indexOf('private func estimateDifference(');
const estimateDifferenceEnd = source.indexOf('private struct SessionMetricValues', estimateDifferenceStart);
const estimateDifferenceSource = source.slice(estimateDifferenceStart, estimateDifferenceEnd);

assert.ok(sessionCardStart >= 0);
assert.doesNotMatch(sessionCardSource, /\.background\(/);
assert.match(source, /if index < taskSessions\.count - 1 \{\s*Divider\(\)/);
assert.match(sessionMetricCardSource, /\.background\(backgroundColor, in: RoundedRectangle/);
assert.match(sessionMetricCardSource, /var backgroundColor: Color = TrackerTheme\.metricCardSurface/);
assert.match(sessionMetricCardSource, /var valueColor: Color = \.primary/);
assert.match(themeSource, /static let cardSurface = surface/);
assert.match(
  themeSource,
  /static let metricCardSurface = Color\(red: 0\.19, green: 0\.19, blue: 0\.20\)/
);
assert.match(source, /private let metricCardBackground = TrackerTheme\.metricCardSurface/);
assert.match(source, /\.background\(\s*TrackerTheme\.cardSurface,\s*in: RoundedRectangle/);
assert.match(source, /return estimates\.reduce\(0, \+\)/);
assert.match(estimateDifferenceSource, /session\.elapsed\(at: metricDate\) - estimate/);

console.log('Session summary layout tests passed.');
