const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const readSource = (relativePath) => fs.readFileSync(
  path.join(__dirname, '..', relativePath),
  'utf8'
);

const liveActivity = readSource('ios/Widget/TimeTrackerLiveActivity.swift');
const activityAttributes = readSource('ios/Shared/TimerActivityAttributes.swift');
const timerSession = readSource('ios/Shared/TimerSession.swift');
const timerStore = readSource('ios/App/TimerStore.swift');
const timerIntents = readSource('ios/Shared/TimerControlIntents.swift');
const timerView = readSource('ios/App/TimerView.swift');

assert.equal((liveActivity.match(/isStale: context\.isStale/g) || []).length, 3);
assert.match(
  liveActivity,
  /if state\.isOvertime \|\|\s*isStale \|\|\s*TimerCountdownTimeline\.isEstimateReached\(/s
);
assert.match(liveActivity, /TimelineView\(\.periodic\(from: \.now, by: 1\)\)/);
assert.match(liveActivity, /Text\("\+"\) \+ Text\(endDate, style: \.timer\)/);
assert.match(
  liveActivity,
  /Text\(TimerClockFormatter\.timerDisplay\(from: difference\)\)/
);
assert.match(activityAttributes, /var isOvertime: Bool/);
assert.match(
  activityAttributes,
  /decodeIfPresent\(Bool\.self, forKey: \.isOvertime\) \?\? false/
);
assert.match(
  timerSession,
  /static func isEstimateReached\(elapsed: TimeInterval, duration: TimeInterval\) -> Bool/
);
assert.match(timerStore, /staleDate:\s*TimerCountdownTimeline\.activityStaleDate/);
assert.match(timerIntents, /staleDate:\s*TimerCountdownTimeline\.activityStaleDate/);
assert.equal((timerIntents.match(/isOvertime: duration\.map/g) || []).length, 2);
assert.match(timerStore, /startEstimateAlertMonitor/);
assert.match(
  timerStore,
  /if becameForeground \{\s*lastForegroundSyncAt = Date\(\)\s*refreshTimerLiveActivityOnForeground\(\)/
);
assert.match(timerStore, /private func refreshTimerLiveActivityOnForeground\(\)/);
assert.match(
  timerStore,
  /countdownEndDate = session\.isPaused\s*\?\s*nil\s*:\s*now\.addingTimeInterval\(timerDurationSeconds - elapsed\)/
);
assert.match(
  timerStore,
  /isOvertime: TimerCountdownTimeline\.isEstimateReached\(\s*elapsed: elapsed,\s*duration: timerDurationSeconds\s*\)/
);
assert.match(
  timerView,
  /if phase == \.active \{\s*store\.refreshFromPersistence\(\)\s*\}\s*store\.setAppIsForeground\(phase == \.active\)/
);
assert.doesNotMatch(timerStore, /autoPauseAndResumeAtEstimate|estimateAutoPauseHandledSessionIDKey/);

console.log('Live Activity overtime transition tests passed.');
