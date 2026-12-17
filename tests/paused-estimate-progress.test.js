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
assert.match(source, /private var estimateCard: some View/);
assert.match(
  source,
  /private var estimateCard: some View \{[\s\S]*?Text\("Estimate"\)[\s\S]*?EstimateProgressBar\(/
);
assert.match(source, /accessibilityDescription: .*progressPercent.*completed/);
assert.doesNotMatch(source, /EstimateProgressMetric|pickerStyle\(\.segmented\)|\.trim\(from: 0, to: selectedProgress\)/);
assert.doesNotMatch(source, /Time left to reach estimate|Time beyond estimate/);
assert.match(source, /NavigationLink\(destination: editDestination\)/);
assert.match(source, /store\.updateActiveSessionEstimate\(estimateSeconds\)/);

console.log('Paused estimate simplicity tests passed.');
