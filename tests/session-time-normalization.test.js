const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const context = {};
vm.createContext(context);
vm.runInContext(
  fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8'),
  context
);
vm.runInContext(
  fs.readFileSync(path.join(__dirname, '..', 'Sync.gs'), 'utf8'),
  context
);

const record = {
  id: 'session-text-date',
  taskId: 'session-text-date',
  activity: 'Draft',
  category: 'Business',
  startTime: '2026-12-17T17:00:00.000Z',
  endTime: '2026-12-17T17:20:00.000Z',
  durationMinutes: 20,
  date: '2026-12-17',
  estimatedDurationMinutes: null,
  estimatedDurationSeconds: null,
  sessionEstimateChangeCount: 0,
  taskEstimateChangeCount: 0,
  timerMode: 'stopwatch',
  status: 'Completed'
};

const session = context.toSessionObject_(record, []);
assert.equal(session.startTime, '2026-12-17T17:00:00.000Z');
assert.equal(session.endTime, '2026-12-17T17:20:00.000Z');
assert.equal(session.interruptionMinutes, 0);

const shortSession = {
  ...record,
  startTime: '2026-12-17T17:00:00.000Z',
  endTime: '2026-12-17T17:00:20.000Z',
  durationMinutes: 2 / 60,
  interruptionOverrideSeconds: 18
};
const adjustedSession = context.toSessionObject_(shortSession, []);
assert.equal(adjustedSession.interruptionMinutes, 18 / 60);
assert.ok(Math.abs(adjustedSession.durationMinutes - 2 / 60) < 1e-12);
assert.equal(adjustedSession.interruptionOverrideSeconds, 18);

const boundedSession = context.toSessionObject_({
  ...shortSession,
  interruptionOverrideSeconds: 30
}, []);
assert.equal(boundedSession.interruptionMinutes, 20 / 60);
assert.equal(boundedSession.durationMinutes, 0);
assert.equal(boundedSession.interruptionOverrideSeconds, 20);

assert.throws(
  () => context.toSessionObject_({ ...record, startTime: 'not-a-date' }, []),
  /start time for session session-text-date is invalid/
);

const sheetDateSerial = 46378.5;
const expectedSheetDate = new Date(
  Date.UTC(1899, 11, 30) + sheetDateSerial * 24 * 60 * 60 * 1000
);
assert.equal(
  context.toValidDate_(sheetDateSerial, 'sheet start time').getTime(),
  expectedSheetDate.getTime()
);

context.SpreadsheetApp = { flush() {} };
context.readSessionSegments_ = () => [];
const segmentRows = [];
const segmentsSheet = {
  getLastRow() { return 1; },
  getRange() {
    return {
      setValues(values) { segmentRows.push(...values); },
      setNumberFormat() { return this; }
    };
  }
};
context.readSessionRecords_ = () => [
  {
    id: 'session-text-start',
    category: 'Business',
    startTime: record.startTime,
    endTime: record.endTime,
    status: 'Completed'
  },
  {
    id: 'session-serial-start',
    category: 'Personal',
    startTime: sheetDateSerial,
    endTime: sheetDateSerial + 0.25,
    status: 'Completed'
  }
];
context.backfillSessionSegments_({}, segmentsSheet);
assert.equal(segmentRows.length, 2);
assert.equal(segmentRows[0][2].toISOString(), record.startTime);
assert.equal(segmentRows[1][2].getTime(), expectedSheetDate.getTime());

context.readSessionRecords_ = () => [
  {
    id: 'session-invalid-start',
    rowNumber: 23,
    category: 'Personal',
    startTime: 'not-a-date',
    status: 'Active'
  }
];
assert.throws(
  () => context.backfillSessionSegments_({}, segmentsSheet),
  /start time for session session-invalid-start in row 23 is invalid/
);

console.log('Session time normalization tests passed.');
