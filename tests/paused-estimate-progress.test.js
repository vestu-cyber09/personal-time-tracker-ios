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
  /private var overviewCard: some View \{[\s\S]*?\.trim\(from: 0, to: progress\)/
);
assert.match(source, /title: "Total duration"[\s\S]*title: "Estimated duration"/);
assert.match(source, /title: overEstimateBy == nil \? "Remaining time" : "Over estimate"/);
assert.match(source, /"Time left to reach estimate"[\s\S]*"Time beyond estimate"/);
assert.doesNotMatch(source, /Text\("Estimate progress"\)|private var progressCard/);
assert.doesNotMatch(source, /EstimateProgressMetric|pickerStyle\(\.segmented\)|\.trim\(from: 0, to: selectedProgress\)/);
assert.match(source, /NavigationLink\(destination: editDestination\)/);
assert.match(source, /store\.updateActiveSessionEstimate\(estimateSeconds\)/);

console.log('Paused estimate simplicity tests passed.');
