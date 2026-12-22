const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const timerView = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(
  timerView,
  /if \(activeSession\.estimatedDurationSeconds \?\? 0\) > 0 \{[\s\S]*isActiveEstimateDetailsPresented = true[\s\S]*\} else \{[\s\S]*prepareActiveEstimateEditor\(for: activeSession\)[\s\S]*isActiveEstimateEditorPresented = true/
);
assert.match(timerView, /@State private var isActiveEstimateEditorPresented = false/);
assert.match(
  timerView,
  /finishActiveEstimateSelection\(\)[\s\S]*isActiveEstimateEditorPresented = false/
);

console.log('Estimate empty-state tests passed.');
