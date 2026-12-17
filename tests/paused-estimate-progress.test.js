const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(source, /if activeSession\.isPaused \{\s*Button[\s\S]*EstimateProgressPreview/);
assert.match(source, /Circle\(\)[\s\S]*?\.trim\(from: 0, to: progress\)/);
assert.match(source, /title: "Total duration"/);
assert.match(source, /title: "Estimated duration"/);
assert.match(source, /title: overEstimateBy == nil \? "Remaining time" : "Over estimate"/);
assert.match(source, /NavigationLink\(destination: editDestination\)/);
assert.match(source, /store\.updateActiveSessionEstimate\(estimateSeconds\)/);

console.log('Paused estimate progress tests passed.');
