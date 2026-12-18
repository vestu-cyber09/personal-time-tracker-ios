const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const readSource = (relativePath) => fs.readFileSync(
  path.join(__dirname, '..', relativePath),
  'utf8'
);

const liveActivity = readSource('ios/Widget/TimeTrackerLiveActivity.swift');
const timerStore = readSource('ios/App/TimerStore.swift');
const timerIntents = readSource('ios/Shared/TimerControlIntents.swift');

assert.equal((liveActivity.match(/isStale: context\.isStale/g) || []).length, 3);
assert.match(liveActivity, /if isStale \|\|\s*TimerCountdownTimeline\.isEstimateReached\(/s);
assert.match(liveActivity, /TimelineView\(\.periodic\(from: \.now, by: 1\)\)/);
assert.match(liveActivity, /Text\("\+"\) \+ Text\(endDate, style: \.timer\)/);
assert.match(timerStore, /staleDate:\s*TimerCountdownTimeline\.activityStaleDate/);
assert.match(timerIntents, /staleDate:\s*TimerCountdownTimeline\.activityStaleDate/);
assert.match(timerStore, /startEstimateAlertMonitor/);
assert.doesNotMatch(timerStore, /autoPauseAndResumeAtEstimate|estimateAutoPauseHandledSessionIDKey/);

console.log('Live Activity overtime transition tests passed.');
