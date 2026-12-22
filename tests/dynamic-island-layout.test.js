const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'Widget', 'TimeTrackerLiveActivity.swift'),
  'utf8'
);

assert.match(source, /compactLeading: \{\s*compactTimerModeIcon\(for: context\.state\)/);
assert.match(source, /minimal: \{\s*compactTimerModeIcon\(for: context\.state\)/);
assert.match(
  source,
  /private func compactTimerModeIcon\([\s\S]*?Image\(systemName: state\.timerDurationSeconds == nil \? "stopwatch" : "timer"\)/
);
assert.doesNotMatch(source, /TimerModeIcon\(\s*mode: state\.timerDurationSeconds/);
assert.doesNotMatch(source, /AxiomLogo|TruthLogo|compactAppIcon/);
assert.match(source, /static let compactTimeColumnWidth: CGFloat = 44/);

const project = fs.readFileSync(path.join(__dirname, '..', 'ios', 'project.yml'), 'utf8');
assert.match(project, /Shared\/TimerModeIcon\.swift/);
assert.match(project, /Widget\/Assets\.xcassets/);

const timerStore = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);
assert.match(timerStore, /if timerMode == \.timer && \(estimatedDurationSeconds \?\? 0\) < 1/);
assert.match(
  timerStore,
  /let timerDurationSeconds = session\.timerMode == \.timer\s*\?\s*session\.estimatedDurationSeconds\.map/
);

console.log('Dynamic Island layout tests passed.');
