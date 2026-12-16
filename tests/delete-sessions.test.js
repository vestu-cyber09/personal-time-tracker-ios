const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const script = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');

function createHarness(records, segments, sleepRows = []) {
  const deletedRows = [];
  const deletedSleepRows = [];
  const lockCalls = [];
  const sleepSheet = {
    getLastRow() { return sleepRows.length + 1; },
    getRange(row, column, rowCount, columnCount) {
      assert.deepEqual([row, column, rowCount, columnCount], [2, 1, sleepRows.length, 11]);
      return { getValues() { return sleepRows; } };
    },
    deleteRows(startRow, rowCount) { deletedSleepRows.push([startRow, rowCount]); }
  };
  const context = {
    LockService: {
      getScriptLock() {
        return {
          waitLock(timeout) { lockCalls.push(['wait', timeout]); },
          releaseLock() { lockCalls.push(['release']); }
        };
      }
    },
    SpreadsheetApp: {
      flush() {},
      openById() {
        return { getSheetByName() { return sleepSheet; } };
      }
    }
  };
  vm.createContext(context);
  vm.runInContext(script, context);

  context.getSessionsSheet_ = () => ({
    deleteRows(startRow, rowCount) { deletedRows.push(['session', startRow, rowCount]); }
  });
  context.getSessionSegmentsSheet_ = () => ({
    deleteRows(startRow, rowCount) { deletedRows.push(['segment', startRow, rowCount]); }
  });
  context.readSessionRecords_ = () => records;
  context.readSessionSegments_ = () => segments;

  return { context, deletedRows, deletedSleepRows, lockCalls };
}

function createSessionSheet(headerRow) {
  const writtenHeaders = [];
  const deletedColumns = [];
  const sheet = {
    getLastColumn() { return headerRow.length; },
    getRange(row, column, rowCount, columnCount) {
      return {
        getValues() {
          const values = headerRow.concat(
            Array(Math.max(0, column - 1 + columnCount - headerRow.length)).fill('')
          );
          return [values.slice(column - 1, column - 1 + columnCount)];
        },
        setValues(values) {
          writtenHeaders.push(values);
          headerRow.splice(column - 1, columnCount, ...values[0]);
        },
        setFontWeight() {},
        setBackground() {},
        setNumberFormat() {}
      };
    },
    deleteColumn(column) {
      deletedColumns.push(column);
      headerRow.splice(column - 1, 1);
    },
    getLastRow() { return 1; },
    setColumnWidth() {}
  };
  return { sheet, writtenHeaders, deletedColumns };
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
    ['segment', 4, 1],
    ['segment', 2, 1],
    ['session', 5, 1],
    ['session', 3, 1]
  ]);
  assert.deepEqual(lockCalls, [['wait', 10000], ['release']]);
}

{
  const { context, deletedSleepRows } = createHarness(
    [{ id: 'sleep-one', status: 'Completed', category: 'Sleep', rowNumber: 3 }],
    [],
    [
      ['2026-12-10', new Date(), new Date(), 480, '', 'sleep-one', '', '', '', '', ''],
      ['2026-12-11', new Date(), new Date(), 420, '', 'keep-this', '', '', '', '', '']
    ]
  );

  const result = context.deleteCompletedSessions_(['sleep-one']);
  assert.equal(result.deletedCount, 1);
  assert.deepEqual(deletedSleepRows, [[2, 1]]);
}

{
  const { context, deletedRows } = createHarness(
    [
      { id: 'session-one', status: 'Completed', rowNumber: 3 },
      { id: 'session-two', status: 'Completed', rowNumber: 4 },
      { id: 'session-three', status: 'Completed', rowNumber: 5 }
    ],
    [
      { sessionId: 'session-one', rowNumber: 2 },
      { sessionId: 'session-two', rowNumber: 3 },
      { sessionId: 'session-three', rowNumber: 4 }
    ]
  );

  const result = context.deleteCompletedSessions_([
    'session-one',
    'session-two',
    'session-three'
  ]);
  assert.equal(result.deletedCount, 3);
  assert.deepEqual(deletedRows, [
    ['segment', 2, 3],
    ['session', 3, 3]
  ]);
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
  const { sheet: sessionSheet, writtenHeaders, deletedColumns } = createSessionSheet(headerRow);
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
    [
      'Estimated Duration in Seconds',
      'Total Elapsed Minutes',
      'Tracked Time from Segments (Minutes)',
      'Other Activities During Pauses (Minutes)',
      'Interruption Minutes',
      'Over/Under Estimate (Minutes)',
      'Task ID'
    ]
  ]]);
  assert.deepEqual(deletedColumns, [8]);
  assert.deepEqual(headerRow, [
    'Session ID',
    'Activity',
    'Category',
    'Start Time',
    'End Time',
    'Duration in Minutes',
    'Date',
    'Estimated Duration in Minutes',
    'Timer Mode',
    'Estimated Duration in Seconds',
    'Total Elapsed Minutes',
    'Tracked Time from Segments (Minutes)',
    'Other Activities During Pauses (Minutes)',
    'Interruption Minutes',
    'Over/Under Estimate (Minutes)',
    'Task ID'
  ]);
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
  const { sheet: sessionSheet, writtenHeaders, deletedColumns } = createSessionSheet(headerRow);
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
    [
      'Estimated Duration in Minutes',
      'Timer Mode',
      'Estimated Duration in Seconds',
      'Total Elapsed Minutes',
      'Tracked Time from Segments (Minutes)',
      'Other Activities During Pauses (Minutes)',
      'Interruption Minutes',
      'Over/Under Estimate (Minutes)',
      'Task ID'
    ]
  ]]);
  assert.deepEqual(deletedColumns, [8]);
  assert.deepEqual(headerRow.slice(7), [
    'Estimated Duration in Minutes',
    'Timer Mode',
    'Estimated Duration in Seconds',
    'Total Elapsed Minutes',
    'Tracked Time from Segments (Minutes)',
    'Other Activities During Pauses (Minutes)',
    'Interruption Minutes',
    'Over/Under Estimate (Minutes)',
    'Task ID'
  ]);
}

{
  const { context } = createHarness([], []);
  const sessionStatusFrom = context.sessionStatusFrom_;

  assert.equal(sessionStatusFrom({ endTime: new Date(), durationMinutes: 1 }, []), 'Completed');
  assert.equal(sessionStatusFrom({ endTime: '', durationMinutes: '' }, [{ endTime: null }]), 'Active');
  assert.equal(sessionStatusFrom({ endTime: '', durationMinutes: 10 }, [{ endTime: new Date() }]), 'Paused');
  assert.equal(sessionStatusFrom({ endTime: '', durationMinutes: 10 }, []), 'Paused');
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
