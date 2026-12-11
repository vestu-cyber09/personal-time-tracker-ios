const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const script = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');

function createHarness(records, segments) {
  const deletedRows = [];
  const lockCalls = [];
  const context = {
    LockService: {
      getScriptLock() {
        return {
          waitLock(timeout) { lockCalls.push(['wait', timeout]); },
          releaseLock() { lockCalls.push(['release']); }
        };
      }
    },
    SpreadsheetApp: { flush() {} }
  };
  vm.createContext(context);
  vm.runInContext(script, context);

  context.getSessionsSheet_ = () => ({
    deleteRow(row) { deletedRows.push(['session', row]); }
  });
  context.getSessionSegmentsSheet_ = () => ({
    deleteRow(row) { deletedRows.push(['segment', row]); }
  });
  context.readSessionRecords_ = () => records;
  context.readSessionSegments_ = () => segments;

  return { context, deletedRows, lockCalls };
}

{
  const { context, deletedRows, lockCalls } = createHarness(
    [
      { id: 'session-one', status: 'Completed', rowNumber: 3 },
      { id: 'session-two', status: 'Completed', rowNumber: 5 }
    ],
    [
      { sessionId: 'session-one', rowNumber: 2 },
      { sessionId: 'session-two', rowNumber: 4 },
      { sessionId: 'keep-this', rowNumber: 6 }
    ]
  );

  const result = context.deleteCompletedSessions_(['session-one', 'session-two']);
  assert.equal(result.deletedCount, 2);
  assert.deepEqual(deletedRows, [
    ['segment', 4],
    ['segment', 2],
    ['session', 5],
    ['session', 3]
  ]);
  assert.deepEqual(lockCalls, [['wait', 10000], ['release']]);
}

{
  const { context, deletedRows } = createHarness(
    [{ id: 'active-one', status: 'Active', rowNumber: 3 }],
    []
  );

  assert.throws(
    () => context.deleteCompletedSessions_(['active-one']),
    /Only completed sessions can be deleted/
  );
  assert.deepEqual(deletedRows, []);
}

{
  const { context, deletedRows } = createHarness([], []);

  assert.throws(
    () => context.deleteCompletedSessions_(['bad id']),
    /session request ID is invalid/
  );
  assert.deepEqual(deletedRows, []);
}

{
  const headerRow = [
    'Session ID',
    'Activity',
    'Category',
    'Start Time',
    'End Time',
    'Duration in Minutes',
    'Date',
    'Status',
    'Estimated Duration in Minutes',
    'Timer Mode',
    ''
  ];
  const writtenHeaders = [];
  const sessionSheet = {
    getRange(row, column, rowCount, columnCount) {
      return {
        getValues() {
          assert.deepEqual([row, column, rowCount, columnCount], [1, 1, 1, 11]);
          return [headerRow];
        },
        setValues(values) {
          writtenHeaders.push(values);
        },
        setFontWeight() {},
        setBackground() {},
        setNumberFormat() {}
      };
    },
    getLastRow() { return 1; },
    setColumnWidth() {}
  };
  const context = {
    SpreadsheetApp: {
      openById() {
        return { getSheetByName() { return sessionSheet; } };
      }
    }
  };
  vm.createContext(context);
  vm.runInContext(script, context);

  assert.equal(context.getSessionsSheet_(), sessionSheet);
  assert.deepEqual(JSON.parse(JSON.stringify(writtenHeaders)), [[
    ['Estimated Duration in Seconds']
  ]]);
  assert.equal(headerRow[0], 'Session ID');
  assert.equal(headerRow[7], 'Status');
}

{
  const headerRow = [
    'Session ID',
    'Activity',
    'Category',
    'Start Time',
    'End Time',
    'Duration in Minutes',
    'Date',
    'Status'
  ];
  const writtenHeaders = [];
  const sessionSheet = {
    getRange(row, column, rowCount, columnCount) {
      return {
        getValues() {
          assert.deepEqual([row, column, rowCount, columnCount], [1, 1, 1, 11]);
          return [headerRow.concat(Array(3).fill(''))];
        },
        setValues(values) { writtenHeaders.push(values); },
        setFontWeight() {},
        setBackground() {},
        setNumberFormat() {}
      };
    },
    getLastRow() { return 1; },
    setColumnWidth() {}
  };
  const context = {
    SpreadsheetApp: {
      openById() {
        return { getSheetByName() { return sessionSheet; } };
      }
    }
  };
  vm.createContext(context);
  vm.runInContext(script, context);

  assert.equal(context.getSessionsSheet_(), sessionSheet);
  assert.deepEqual(JSON.parse(JSON.stringify(writtenHeaders)), [[
    ['Estimated Duration in Minutes', 'Timer Mode', 'Estimated Duration in Seconds']
  ]]);
}

{
  const context = {};
  vm.createContext(context);
  vm.runInContext(script, context);
  context.getConfiguredCategories_ = () => ['Business', 'Sleep'];

  assert.deepEqual(
    JSON.parse(JSON.stringify(context.validateSessionInput_({
      activity: 'Design work',
      category: 'Business',
      timerMode: 'timer',
      estimatedDurationMinutes: 45
    }))),
    {
      activity: 'Design work',
      category: 'Business',
      timerMode: 'timer',
      estimatedDurationMinutes: 45,
      estimatedDurationSeconds: 2700
    }
  );
  assert.throws(
    () => context.validateSessionInput_({
      activity: 'Design work',
      category: 'Business',
      timerMode: 'timer'
    }),
    /Set a timer duration/
  );
  assert.throws(
    () => context.validateSessionInput_({
      activity: 'Design work',
      category: 'Business',
      timerMode: 'stopwatch',
      estimatedDurationMinutes: 1441
    }),
    /Estimated duration must be/
  );
  assert.deepEqual(
    JSON.parse(JSON.stringify(context.validateSessionInput_({
      activity: 'Read one page',
      category: 'Business',
      timerMode: 'stopwatch',
      estimatedDurationSeconds: 1
    }))),
    {
      activity: 'Read one page',
      category: 'Business',
      timerMode: 'stopwatch',
      estimatedDurationMinutes: 0,
      estimatedDurationSeconds: 1
    }
  );
}

{
  const context = {};
  vm.createContext(context);
  vm.runInContext(script, context);

  const date = value => vm.runInContext(`new Date('${value}')`, context);
  const startTime = date('2026-12-11T04:30:00.000Z');
  const endTime = date('2026-12-11T05:15:00.000Z');
  const session = context.toSessionObject_({
    id: 'session-summary',
    activity: 'Design work',
    category: 'Business',
    startTime,
    endTime,
    durationMinutes: 40,
    estimatedDurationMinutes: 30,
    timerMode: 'timer',
    date: '2026-12-11',
    status: 'Completed'
  }, [
    { startTime, endTime: date('2026-12-11T04:50:00.000Z') },
    { startTime: date('2026-12-11T04:55:00.000Z'), endTime }
  ]);

  assert.equal(session.durationMinutes, 40);
  assert.equal(session.interruptionMinutes, 5);
  assert.equal(session.estimatedDurationMinutes, 30);
  assert.equal(session.timerMode, 'timer');
}
