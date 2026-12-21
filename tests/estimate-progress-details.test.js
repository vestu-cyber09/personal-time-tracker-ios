const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
const viewStart = source.indexOf('private struct EstimateProgressDetailsView<');
const viewEnd = source.indexOf('\nstruct TimerView:', viewStart);
const viewSource = source.slice(viewStart, viewEnd);

assert.ok(viewStart >= 0);
assert.ok(viewEnd > viewStart);
assert.match(viewSource, /title: "Spent"/);
assert.match(viewSource, /title: overEstimateBy == nil \? "Remaining" : "Over"/);
assert.match(viewSource, /private var selectedProgressPercent:[\s\S]*100 - progressPercent/);
assert.match(viewSource, /\.trim\(from: 0, to: selectedProgress\)/);
assert.match(viewSource, /String\(format: "%.2f%%", selectedProgressPercent\)/);
assert.match(viewSource, /\.font\(\.headline\.weight\(\.bold\)\)\s*\.monospacedDigit\(\)\s*\.lineLimit\(1\)\s*\.minimumScaleFactor\(0\.75\)/);
assert.match(viewSource, /\.frame\(width: 88\)/);
assert.match(viewSource, /selectedMetric == \.spent \? "Completed" : "Remaining"/);
assert.match(viewSource, /Text\("Estimate changed"\)/);
assert.match(viewSource, /Total change: /);
assert.match(viewSource, /initialEstimatedDurationSeconds/);
assert.doesNotMatch(viewSource, /title: "Used"|title: "Left"/);
assert.doesNotMatch(viewSource, /private func metricRow\(/);

console.log('Estimate progress details tests passed.');
