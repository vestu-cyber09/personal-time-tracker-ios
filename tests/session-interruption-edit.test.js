const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '..');
const codeSource = fs.readFileSync(path.join(root, 'Code.gs'), 'utf8');
const syncSource = fs.readFileSync(path.join(root, 'Sync.gs'), 'utf8');
const storeSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);
const dashboardSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const sessionSource = fs.readFileSync(
  path.join(root, 'ios', 'Shared', 'TimerSession.swift'),
  'utf8'
);

assert.match(syncSource, /case 'updateSessionInterruption':\s*result = updateSessionInterruption_\(/);
assert.match(storeSource, /action: "updateSessionInterruption"[\s\S]*parameters: \[action\.sessionID, interruptionSeconds\]/);
assert.match(dashboardSource, /TimerView\.DurationWheel\([\s\S]*maximumDurationSeconds: maximumDurationSeconds/);
assert.match(dashboardSource, /store\.updateSessionInterruption\(\s*session,\s*seconds: selectedDurationSeconds/);
assert.match(sessionSource, /interruptionOverrideSeconds/);

const context = {};
vm.createContext(context);
vm.runInContext(codeSource, context);

const record = {
  id: 'session-20-seconds',
  rowNumber: 2,
  startTime: new Date('2026-12-17T17:00:00.000Z'),
  endTime: new Date('2026-12-17T17:00:20.000Z'),
  status: 'Completed',
  interruptionOverrideSeconds: '',
  durationMinutes: 20 / 60
};
const writes = [];
const sheet = {
  getRange(row, column) {
    return {
      setValue(value) {
        writes.push({ row, column, value });
        if (column === 6) record.durationMinutes = value;
        if (column === 21) record.interruptionOverrideSeconds = value;
        return this;
      },
      setNumberFormat() {
        return this;
      }
    };
  }
};

context.validateSessionId_ = () => {};
context.LockService = {
  getScriptLock: () => ({ waitLock() {}, releaseLock() {} })
};
context.SpreadsheetApp = { flush() {} };
context.getSessionsSheet_ = () => sheet;
context.getSessionSegmentsSheet_ = () => ({});
context.backfillSessionSegments_ = () => {};
context.readSessionSegments_ = () => [];
context.readSessionRecords_ = () => [record];
context.sessionSegmentsFor_ = () => [];
context.writeSessionCalculatedFormulas_ = () => {};
context.recordSessionSyncChange_ = () => {};
context.toSessionObject_ = item => ({
  ...item,
  interruptionOverrideSeconds: Number(item.interruptionOverrideSeconds)
});

const updated = context.updateSessionInterruption_('session-20-seconds', '18');
assert.equal(updated.interruptionOverrideSeconds, 18);
assert.ok(Math.abs(record.durationMinutes - 2 / 60) < 1e-12);
assert.equal(record.interruptionOverrideSeconds, 18);

const previousWriteCount = writes.length;
assert.throws(
  () => context.updateSessionInterruption_('session-20-seconds', 21),
  /Interruption cannot exceed the session total duration/
);
assert.equal(writes.length, previousWriteCount, 'an over-limit edit leaves metrics unchanged');

assert.throws(
  () => context.updateSessionInterruption_('session-20-seconds', -1),
  /cannot be negative/
);

record.status = 'Paused';
assert.throws(
  () => context.updateSessionInterruption_('session-20-seconds', 10),
  /Only completed sessions/
);

const trackedContext = {};
vm.createContext(trackedContext);
vm.runInContext(codeSource, trackedContext);
vm.runInContext(syncSource, trackedContext);
const sessionStart = new Date('2026-12-17T17:00:00.000Z');
const target = {
  id: 'target',
  rowNumber: 2,
  startTime: sessionStart,
  endTime: new Date(sessionStart.getTime() + 20_000),
  durationMinutes: 10 / 60,
  status: 'Completed',
  date: '2026-12-17',
  taskId: 'target',
  activity: 'Draft',
  category: 'Business',
  timerMode: 'stopwatch',
  interruptionOverrideSeconds: ''
};
const otherSession = {
  id: 'other',
  rowNumber: 3,
  startTime: new Date(sessionStart.getTime() + 10_000),
  endTime: new Date(sessionStart.getTime() + 15_000),
  durationMinutes: 5 / 60,
  status: 'Completed',
  date: '2026-12-17',
  taskId: 'other',
  activity: 'Review',
  category: 'Studies',
  timerMode: 'stopwatch',
  interruptionOverrideSeconds: ''
};
const segmentsByID = {
  target: [{
    sessionId: 'target',
    startTime: sessionStart,
    endTime: new Date(sessionStart.getTime() + 10_000)
  }],
  other: [{
    sessionId: 'other',
    startTime: new Date(sessionStart.getTime() + 10_000),
    endTime: new Date(sessionStart.getTime() + 15_000)
  }]
};
const trackedSheet = {
  getRange(row, column) {
    return {
      setValue(value) {
        if (row === 2 && column === 6) target.durationMinutes = value;
        if (row === 2 && column === 21) target.interruptionOverrideSeconds = value;
        return this;
      },
      setNumberFormat() {
        return this;
      }
    };
  }
};
trackedContext.validateSessionId_ = () => {};
trackedContext.LockService = {
  getScriptLock: () => ({ waitLock() {}, releaseLock() {} })
};
trackedContext.SpreadsheetApp = { flush() {} };
trackedContext.getSessionsSheet_ = () => trackedSheet;
trackedContext.getSessionSegmentsSheet_ = () => ({});
trackedContext.backfillSessionSegments_ = () => {};
trackedContext.readSessionSegments_ = () => [];
trackedContext.readSessionRecords_ = () => [target, otherSession];
trackedContext.sessionSegmentsFor_ = (_segments, id) => segmentsByID[id] || [];
trackedContext.writeSessionCalculatedFormulas_ = () => {};
trackedContext.recordSessionSyncChange_ = () => {};

const trackedUpdate = trackedContext.updateSessionInterruption_('target', 8);
assert.ok(Math.abs(target.durationMinutes - 7 / 60) < 1e-12);
assert.ok(Math.abs(trackedUpdate.durationMinutes - 7 / 60) < 1e-12);
assert.equal(trackedUpdate.interruptionOverrideSeconds, 8);

console.log('Session interruption edit tests passed.');
