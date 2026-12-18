const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(source, /if activeSession\.isPaused \{\s*Button[\s\S]*EstimateProgressPreview/);
assert.match(source, /private struct EstimateProgressBar: View/);
assert.match(source, /\.frame\(height: 30\)/);
assert.match(
  source,
  /private var overviewCard: some View \{[\s\S]*?\.trim\(from: 0, to: selectedProgress\)/
);
assert.match(source, /title: "Spent"/);
assert.match(source, /title: overEstimateBy == nil \? "Remaining" : "Over"/);
assert.match(source, /selectedMetric == \.spent \? progress : 1 - progress/);
assert.match(source, /if selectedMetric == \.spent \{\s*return progressPercent/);
assert.match(source, /return estimate == nil \? 0 : 100 - progressPercent/);
assert.match(source, /Text\("Estimate changed"\)/);
assert.match(source, /initialEstimatedDurationSeconds/);
assert.doesNotMatch(source, /Text\("Estimate progress"\)|private var progressCard/);
assert.doesNotMatch(source, /title: "Used"|title: "Left"|private func metricRow\(/);
assert.match(source, /NavigationLink\(destination: editDestination\)/);
assert.match(source, /store\.updateActiveSessionEstimate\(estimateSeconds\)/);

console.log('Paused estimate simplicity tests passed.');
