const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'Shared', 'TimerControlIntents.swift'),
  'utf8'
);
const alarmServiceSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerAlarmService.swift'),
  'utf8'
);
const timerStoreSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);
const enumSource = source
  .split('enum TimerAlarmStyle')[1]
  .split('var id:')[0];
const cases = [...enumSource.matchAll(/^    case (\w+)$/gm)].map(
  (match) => match[1]
);

assert.equal(cases.length, 30);
assert.equal(cases.includes('soft'), false);
assert.equal(cases.includes('sea'), false);
assert.equal(cases.includes('siren'), false);
assert.match(source, /case \.softTwo:\s*return "Soft"/);
assert.match(source, /case \.seaTwo:\s*return "Sea"/);
assert.match(source, /case \.sirenTwo:\s*return "Siren"/);
assert.match(source, /static let deletedAlarmStylesKey/);
assert.match(source, /static func removeStyle/);
assert.match(source, /case \.crystal:\s*return "Crystal"/);
assert.match(source, /case \.dawn:\s*return "Dawn"/);
assert.match(source, /case \.tempo:\s*return "Tempo"/);
assert.match(
  source,
  /case \.vibrationTwo:\s*return "TimerVibrationTwoAlarm\.wav"/
);
assert.match(
  alarmServiceSource,
  /style == \.vibrationTwo \? \.heavy : \.medium/
);
assert.match(alarmServiceSource, /impactOccurred\(intensity: 1\)/);
assert.match(timerStoreSource, /let pauseAt = estimateDeadline\.addingTimeInterval\(0\.1\)/);
assert.match(timerStoreSource, /let resumeAt = estimateDeadline\.addingTimeInterval\(0\.3\)/);
assert.match(
  timerStoreSource,
  /await togglePause\(at: pauseAt, synchronizeAfter: false\)/
);
assert.match(
  timerStoreSource,
  /await togglePause\(at: resumeAt, synchronizeAfter: false\)/
);
assert.doesNotMatch(timerStoreSource, /triggerCompletionAlert/);
assert.doesNotMatch(timerStoreSource, /TimerAlarmNotifications\.schedule/);
assert.doesNotMatch(source, /TimerAlarmNotifications\.schedule/);
const orderedStyles = source
  .split('static var orderedStyles')[1]
  .split('static func saveStyleOrder')[0];
assert.match(
  orderedStyles,
  /let remaining = availableStyles\.filter \{ seen\.insert\(\$0\)\.inserted \}/
);

console.log('Alarm style ordering, selection, and deletion tests passed.');
