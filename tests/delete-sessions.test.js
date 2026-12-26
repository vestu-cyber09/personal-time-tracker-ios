const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const script = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');

function createHarness(records, segments, sleepRows = [], existingSessionRows = []) {
  const deletedRows = [];
  const deletedSleepRows = [];
  const restoredSessionRows = [];
  const restoredSegmentRows = [];
  const restoredSleepRows = [];
  const lockCalls = [];
  const backupRows = [];
  const backupHeaders = [
    'Backed Up At',
    'Expires At',
    'Source',
    'Session ID',
    'Original Row JSON'
  ];
  const backupSheet = {
    getLastRow() { return backupRows.length + 1; },
    getRange(row, column, rowCount, columnCount) {
      if (row === 1) {
        return {
          getValues() { return [backupHeaders]; }
        };
      }
      return {
        setValues(values) {
          assert.equal(column, 1);
          assert.equal(columnCount, backupHeaders.length);
          backupRows.push(...values);
        },
        getValues() {
          return backupRows.slice(row - 2, row - 2 + rowCount);
        }
      };
    },
    deleteRows(startRow, rowCount) {
      backupRows.splice(startRow - 2, rowCount);
    }
  };
  const sleepSheet = {
    getLastRow() { return sleepRows.length + 1; },
    getRange(row, column, rowCount, columnCount) {
      if (row === 2 && column === 1 && rowCount === sleepRows.length &&
          columnCount === 11) {
        return { getValues() { return sleepRows; } };
      }
      return {
        getValues() {
          if (column === 1 && columnCount === 11) {
            return [sleepRows[row - 2]];
          }
          return [];
        },
        setValues(values) {
          assert.equal(column, 1);
          assert.equal(columnCount, 11);
          restoredSleepRows.push(...values);
        },
        setFormula() { return this; },
        setNumberFormat() { return this; }
      };
    },
    deleteRows(startRow, rowCount) { deletedSleepRows.push([startRow, rowCount]); }
  };
  const context = {
    SESSION_SEGMENTS_HEADERS: [
      'Session ID',
      'Category',
      'Segment Start',
      'Segment End'
    ],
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
        return {
          getSheetByName(name) {
            if (name === 'Sleep Log') {
              return sleepSheet;
            }
            if (name === 'Deleted Backup') {
              return backupSheet;
            }
            return null;
          }
        };
      }
    }
  };
  vm.createContext(context);
  vm.runInContext(script, context);
  context.recordSyncChanges_ = () => {};
  context.recordSessionSyncChange_ = () => {};
  const sessionColumnCount = vm.runInContext('SESSION_HEADERS.length', context);

  const sessionsSheet = {
    getLastRow() { return existingSessionRows.length + 1; },
    getRange(row, column, rowCount, columnCount) {
      return {
        getValues() {
          return existingSessionRows
            .slice(row - 2, row - 2 + rowCount)
            .map(values => Array.from(
              { length: columnCount },
              (_, index) => values[column - 1 + index] ?? ''
            ));
        },
        setValues(values) {
          if (column === 1 && columnCount === sessionColumnCount) {
            restoredSessionRows.push(...values);
            existingSessionRows.push(...values);
            return;
          }
          values.forEach((valueRow, index) => {
            valueRow.forEach((value, valueIndex) => {
              existingSessionRows[row - 2 + index][column - 1 + valueIndex] = value;
            });
          });
        },
        setNumberFormat() {}
      };
    },
    deleteRows(startRow, rowCount) { deletedRows.push(['session', startRow, rowCount]); }
  };
  const segmentsSheet = {
    getLastRow() { return restoredSegmentRows.length + 1; },
    getRange(row, column, rowCount, columnCount) {
      return {
        getValues() {
          if (column === 1 && columnCount === 4) {
            const existing = restoredSegmentRows
              .slice(row - 2, row - 2 + rowCount);
            return existing.length > 0
              ? existing
              : [Array(columnCount).fill(`segment-${row}`)];
          }
          return [[`segment-${row}`]];
        },
        setValues(values) {
          assert.equal(column, 1);
          assert.equal(columnCount, 4);
          restoredSegmentRows.push(...values);
        },
        setNumberFormat() { return this; }
      };
    },
    deleteRows(startRow, rowCount) { deletedRows.push(['segment', startRow, rowCount]); }
  };
  context.getSessionsSheet_ = () => sessionsSheet;
  context.getSessionSegmentsSheet_ = () => segmentsSheet;
  context.writeSessionCalculatedFormulas_ = () => {};
  context.writeSleepAnalysisFormulas_ = () => {};
  context.readSessionRecords_ = () => records;
  context.readSessionSegments_ = () => segments;

  return {
    context,
    deletedRows,
    deletedSleepRows,
    lockCalls,
    backupRows,
    backupSheet,
    existingSessionRows,
    restoredSessionRows,
    restoredSegmentRows,
    restoredSleepRows
  };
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
  const { context, deletedRows, lockCalls, backupRows } = createHarness(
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
  assert.equal(backupRows.length, 4);
  assert.deepEqual(
    backupRows.map(function (row) { return row[2]; }),
    ['Sessions', 'Sessions', 'Session Segments', 'Session Segments']
  );
}

{
  const { context, deletedRows } = createHarness(
    [{ id: 'session-one', status: 'Completed', rowNumber: 3, duplicateRowNumbers: [3, 4] }],
    []
  );
  const result = context.deleteCompletedSessions_(['session-one']);
  assert.equal(result.deletedCount, 1);
  assert.deepEqual(deletedRows, [['session', 3, 2]]);
}

{
  const {
    context,
    backupRows,
    restoredSessionRows,
    restoredSegmentRows,
    restoredSleepRows
  } = createHarness([], []);
  const now = new Date();
  backupRows.push([
    now,
    new Date(now.getTime() + 1000),
    'Sessions',
    'session-one',
    JSON.stringify([
      'session-one', 'Writing', 'Business', now, now, 1, now, 0, 'timer',
      60, 1, 1, 0, 0, 0, 'task-one', 0, 0, 60, 'Review the launch plan'
    ])
  ]);
  backupRows.push([
    now,
    new Date(now.getTime() + 1000),
    'Session Segments',
    'session-one',
    JSON.stringify(['session-one', 'Business', now, now])
  ]);
  backupRows.push([
    now,
    new Date(now.getTime() + 1000),
    'Sleep Log',
    'session-one',
    JSON.stringify([
      '2026-12-10', now, now, 480, 4, 'session-one', 'Reading',
      10, 20, 0, 15
    ])
  ]);

  const deleted = context.getDeletedSessions_();
  assert.equal(deleted.sessions.length, 1);
  assert.equal(deleted.sessions[0].id, 'session-one');
  assert.equal(deleted.sessions[0].details, 'Review the launch plan');
  assert.equal(deleted.sessions[0].segments.length, 1);

  const restored = context.restoreDeletedSessions_(['session-one']);
  assert.equal(restored.changedCount, 1);
  assert.equal(backupRows.length, 0);
  assert.equal(restoredSessionRows.length, 1);
  assert.equal(restoredSessionRows[0][0], 'session-one');
  assert.equal(restoredSessionRows[0][15], 'task-one');
  assert.equal(restoredSessionRows[0][16], 0);
  assert.equal(restoredSessionRows[0][17], 0);
  assert.equal(restoredSessionRows[0][19], 'Review the launch plan');
  assert.equal(restoredSegmentRows.length, 1);
  assert.equal(restoredSegmentRows[0][0], 'session-one');
  assert.equal(restoredSleepRows.length, 1);
  assert.equal(restoredSleepRows[0][0].toISOString().slice(0, 10), '2026-12-10');
  assert.equal(restoredSleepRows[0][5], 'session-one');

  const permanent = context.permanentlyDeleteDeletedSessions_(['session-one']);
  assert.equal(permanent.changedCount, 0);
}

{
  const { context, backupRows } = createHarness([], []);
  const backedUpAt = new Date('2026-12-19T10:00:00.000Z');
  const expiresAt = new Date('2027-01-18T10:00:00.000Z');
  for (let index = 0; index < 51; index += 1) {
    const sessionID = `session-${String(index).padStart(2, '0')}`;
    backupRows.push([
      backedUpAt,
      expiresAt,
      'Sessions',
      sessionID,
      JSON.stringify([
        sessionID, 'Activity', 'Business', backedUpAt, expiresAt, 1, backedUpAt,
        0, 'stopwatch', null, '', '', '', '', '', sessionID, 0, 0, null
      ])
    ]);
  }

  const firstPage = context.getDeletedSessions_(0);
  const secondPage = context.getDeletedSessions_(firstPage.nextOffset);
  const fullResult = context.getDeletedSessions_();

  assert.equal(firstPage.sessions.length, 50);
  assert.equal(firstPage.nextOffset, 50);
  assert.equal(secondPage.sessions.length, 1);
  assert.equal(secondPage.nextOffset, null);
  assert.equal(fullResult.sessions.length, 51);
}

{
  const { context, backupRows } = createHarness([], []);
  const backedUpAt = new Date('2026-12-18T10:00:00.000Z');
  const startTime = new Date('2026-12-17T17:00:00.000Z');
  const startTimeSerial =
    (startTime.getTime() - Date.UTC(1899, 11, 30)) / (24 * 60 * 60 * 1000);
  backupRows.push([
    backedUpAt,
    new Date('2027-06-18T10:00:00.000Z'),
    'Sessions',
    'numeric-session',
    JSON.stringify([
      'numeric-session', 123, 456, startTimeSerial, startTimeSerial + 0.5,
      30, '2026-12-17', 0, 1, 1800, 30, 30, 0, 0, 0, 789, 0, 0, 1800
    ])
  ]);
  backupRows.push([
    backedUpAt,
    new Date('2027-06-18T10:00:00.000Z'),
    'Session Segments',
    'numeric-session',
    JSON.stringify(['numeric-session', 456, startTimeSerial, startTimeSerial + 0.5])
  ]);

  const deleted = context.getDeletedSessions_();
  assert.equal(deleted.sessions.length, 1);
  assert.equal(deleted.sessions[0].activity, '123');
  assert.equal(deleted.sessions[0].category, '456');
  assert.equal(deleted.sessions[0].taskId, '789');
  assert.equal(deleted.sessions[0].timerMode, '1');
  assert.equal(deleted.sessions[0].startTime, startTime.toISOString());
  assert.equal(deleted.sessions[0].segments[0].startTime, startTime.toISOString());
  assert.equal(deleted.sessions[0].backedUpAt, backedUpAt.toISOString());
}

{
  const {
    context,
    backupRows,
    restoredSessionRows,
    restoredSegmentRows
  } = createHarness([], []);
  const earlier = new Date('2026-12-10T10:00:00.000Z');
  const later = new Date('2026-12-11T10:00:00.000Z');
  const expiresAt = new Date('2027-06-11T10:00:00.000Z');
  backupRows.push(
    [
      earlier,
      expiresAt,
      'Sessions',
      'session-one',
      JSON.stringify([
        'session-one', 'Old title', 'Business', earlier, earlier, 1, earlier,
        0, 'timer', 60, 1, 1, 0, 0, 0, 'task-one'
      ])
    ],
    [
      earlier,
      expiresAt,
      'Session Segments',
      'session-one',
      JSON.stringify(['session-one', 'Business', earlier, earlier])
    ],
    [
      later,
      expiresAt,
      'Sessions',
      'session-one',
      JSON.stringify([
        'session-one', 'Latest title', 'Business', later, later, 2, later,
        0, 'timer', 60, 2, 2, 0, 0, 0, 'task-one'
      ])
    ],
    [
      later,
      expiresAt,
      'Session Segments',
      'session-one',
      JSON.stringify(['session-one', 'Business', later, later])
    ],
    [
      later,
      expiresAt,
      'Session Segments',
      'session-one',
      JSON.stringify(['session-one', 'Business', later, later])
    ]
  );

  const deleted = context.getDeletedSessions_();
  assert.equal(deleted.sessions.length, 1);
  assert.equal(deleted.sessions[0].activity, 'Latest title');
  assert.equal(deleted.sessions[0].segments.length, 1);
  assert.equal(deleted.sessions[0].segments[0].startTime, later.toISOString());

  const restored = context.restoreDeletedSessions_(['session-one']);
  assert.equal(restored.changedCount, 1);
  assert.equal(backupRows.length, 0);
  assert.equal(restoredSessionRows.length, 1);
  assert.equal(restoredSessionRows[0][1], 'Latest title');
  assert.equal(restoredSessionRows[0][3].toISOString(), later.toISOString());
  assert.equal(restoredSegmentRows.length, 1);
  assert.equal(restoredSegmentRows[0][2].toISOString(), later.toISOString());
}

{
  const { context, backupRows } = createHarness([], []);
  const now = new Date();
  backupRows.push([
    now,
    new Date(now.getTime() + 1000),
    'Sessions',
    'session-without-estimates',
    JSON.stringify([
      'session-without-estimates', 'Untitled', 'Personal',
      now.toISOString(), '', '', '2026-12-11', '', '', '', 0, 0, 0, 0, 0,
      'task-one'
    ])
  ]);

  const deleted = context.getDeletedSessions_();
  assert.equal(deleted.sessions.length, 1);
  assert.equal(deleted.sessions[0].durationMinutes, null);
  assert.equal(deleted.sessions[0].estimatedDurationMinutes, null);
  assert.equal(deleted.sessions[0].estimatedDurationSeconds, null);
}

{
  const existingSession = [
    'session-one', 'Already restored', 'Business', new Date(), new Date(), 1,
    new Date(), 0, 'timer', 60, 1, 1, 0, 0, 0, 'task-one'
  ];
  const {
    context,
    backupRows,
    existingSessionRows,
    restoredSessionRows,
    restoredSegmentRows
  } = createHarness([], [], [], [existingSession]);
  const now = new Date();
  backupRows.push(
    [
      now,
      new Date(now.getTime() + 1000),
      'Sessions',
      'session-one',
      JSON.stringify(existingSession)
    ],
    [
      now,
      new Date(now.getTime() + 1000),
      'Session Segments',
      'session-one',
      JSON.stringify(['session-one', 'Business', now, now])
    ]
  );

  const restored = context.restoreDeletedSessions_(['session-one']);
  assert.equal(restored.changedCount, 1);
  assert.equal(backupRows.length, 0);
  assert.equal(existingSessionRows.length, 1);
  assert.equal(restoredSessionRows.length, 0);
  assert.equal(restoredSegmentRows.length, 1);
}

{
  const { context, backupRows } = createHarness([], []);
  const now = new Date();
  backupRows.push(
    [now, new Date(now.getTime() - 1000), 'Sessions', 'expired', '{}'],
    [now, new Date(now.getTime() + 1000), 'Sessions', 'active', '{}']
  );

  context.cleanupDeletedBackup_();

  assert.equal(backupRows.length, 1);
  assert.equal(backupRows[0][3], 'active');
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
  const { context, deletedRows } = createHarness([], []);
  const result = context.deleteCompletedSessions_(['session-gone']);
  assert.equal(result.deletedCount, 1);
  assert.equal(result.alreadyAbsentCount, 1);
  assert.deepEqual(deletedRows, []);
  const retriedResult = context.deleteCompletedSessions_(['session-gone']);
  assert.equal(retriedResult.deletedCount, 1);
  assert.equal(retriedResult.alreadyAbsentCount, 1);
  assert.deepEqual(deletedRows, []);
}

{
  const { context, backupRows, deletedRows } = createHarness(
    [{ id: 'session-one', status: 'Completed', rowNumber: 3 }],
    [{ sessionId: 'session-gone', rowNumber: 7 }]
  );
  const result = context.deleteCompletedSessions_(['session-one', 'session-gone']);
  assert.equal(result.deletedCount, 2);
  assert.equal(result.alreadyAbsentCount, 1);
  assert.equal(backupRows.length, 1);
  assert.deepEqual(deletedRows, [['session', 3, 1]]);
}

{
  const { context, backupRows, deletedRows } = createHarness([], []);
  const now = new Date();
  backupRows.push([
    now,
    new Date(now.getTime() + 24 * 60 * 60 * 1000),
    'Sessions',
    'session-gone',
    JSON.stringify(['session-gone'])
  ]);

  const result = context.deleteCompletedSessions_(['session-gone']);
  assert.equal(result.deletedCount, 1);
  assert.equal(backupRows.length, 1);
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
      'Task ID',
      'Estimate Changes in Session',
      'Estimate Changes for Task',
      'Initial Estimated Duration in Seconds',
      'Details',
      'Interruption Override in Seconds',
      'Status'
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
    'Task ID',
    'Estimate Changes in Session',
    'Estimate Changes for Task',
    'Initial Estimated Duration in Seconds',
    'Details',
    'Interruption Override in Seconds',
    'Status'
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
      'Task ID',
      'Estimate Changes in Session',
      'Estimate Changes for Task',
      'Initial Estimated Duration in Seconds',
      'Details',
      'Interruption Override in Seconds',
      'Status'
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
    'Task ID',
    'Estimate Changes in Session',
    'Estimate Changes for Task',
    'Initial Estimated Duration in Seconds',
    'Details',
    'Interruption Override in Seconds',
    'Status'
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
      details: null,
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
      details: null,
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

function createIntervalDeletionHarness(initialSegments, status = 'Completed') {
  const start = new Date('2026-12-16T09:00:00.000Z');
  const end = new Date('2026-12-16T10:00:00.000Z');
  const record = {
    id: 'session-one',
    taskId: 'session-one',
    activity: 'Design work',
    category: 'Business',
    startTime: start,
    endTime: end,
    durationMinutes: 60,
    date: '2026-12-16',
    status,
    rowNumber: 2,
    timerMode: 'stopwatch'
  };
  const records = [record];
  const sessionValues = [
    record.id,
    record.activity,
    record.category,
    start,
    end,
    60,
    record.date,
    '',
    record.timerMode,
    '',
    60,
    60,
    0,
    0,
    '',
    record.taskId,
    0,
    0,
    ''
  ];
  const segments = initialSegments.map(([segmentStart, segmentEnd]) => ({
    sessionId: 'session-one',
    category: 'Business',
    startTime: new Date(segmentStart),
    endTime: new Date(segmentEnd),
    rowNumber: 0
  }));
  const deletedRows = [];
  const backupRows = [];
  const backupHeaders = [
    'Backed Up At',
    'Expires At',
    'Source',
    'Session ID',
    'Original Row JSON'
  ];
  const backupSheet = {
    getLastRow() { return backupRows.length + 1; },
    getRange(row, column, rowCount, columnCount) {
      if (row === 1) {
        return { getValues() { return [backupHeaders]; } };
      }
      return {
        getValues() {
          return backupRows.slice(row - 2, row - 2 + rowCount);
        },
        setValues(values) {
          assert.equal(column, 1);
          assert.equal(columnCount, backupHeaders.length);
          backupRows.push(...values);
        }
      };
    }
  };
  const refreshSegmentRows = () => {
    segments.sort((a, b) => a.startTime - b.startTime);
    segments.forEach((segment, index) => { segment.rowNumber = index + 2; });
  };
  refreshSegmentRows();

  const makeRange = (sheetType, row, column, rowCount = 1, columnCount = 1) => ({
    getValues() {
      if (sheetType === 'sessions') {
        return [sessionValues.slice(column - 1, column - 1 + columnCount)];
      }
      if (sheetType === 'segments') {
        const segment = segments.find(item => item.rowNumber === row);
        return [[segment.sessionId, segment.category, segment.startTime, segment.endTime]
          .slice(column - 1, column - 1 + columnCount)];
      }
      return [];
    },
    getFormulas() {
      return Array.from({ length: rowCount }, () => Array(columnCount).fill(''));
    },
    setValue(value) {
      if (sheetType === 'segments') {
        const segment = segments.find(item => item.rowNumber === row);
        if (column === 3) segment.startTime = value;
        if (column === 4) segment.endTime = value;
        refreshSegmentRows();
      }
    },
    setValues(values) {
      if (sheetType === 'segments') {
        const value = values[0];
        segments.push({
          sessionId: value[0],
          category: value[1],
          startTime: value[2],
          endTime: value[3],
          rowNumber: segments.length + 2
        });
        refreshSegmentRows();
      } else if (sheetType === 'sessions') {
        record.startTime = values[0][0];
        record.endTime = values[0][1];
        record.durationMinutes = values[0][2];
        record.date = values[0][3];
      }
    },
    setNumberFormat() { return this; },
    setFormulas() { return this; }
  });
  const sessionsSheet = {
    getLastRow() { return records.length + 1; },
    getRange(row, column, rowCount, columnCount) {
      return makeRange('sessions', row, column, rowCount, columnCount);
    },
    deleteRows(row, count) {
      deletedRows.push(['session', row, count]);
      records.splice(records.findIndex(item => item.rowNumber === row), count);
    }
  };
  const segmentsSheet = {
    getLastRow() { return segments.length + 1; },
    getRange(row, column, rowCount, columnCount) {
      return makeRange('segments', row, column, rowCount, columnCount);
    },
    deleteRows(row, count) {
      deletedRows.push(['segment', row, count]);
      segments.splice(row - 2, count);
      refreshSegmentRows();
    }
  };
  const sleepSheet = { getLastRow() { return 1; } };
  const context = {
    Date,
    TIME_ZONE: 'UTC',
    SPREADSHEET_ID: 'test-sheet',
    SLEEP_SHEET_NAME: 'Sleep Log',
    SLEEP_HEADERS: Array(11).fill(''),
    DELETED_BACKUP_HEADERS: backupHeaders,
    SESSION_SEGMENTS_HEADERS: ['Session ID', 'Category', 'Segment Start', 'Segment End'],
    LockService: {
      getScriptLock() {
        return { waitLock() {}, releaseLock() {} };
      }
    },
    SpreadsheetApp: {
      flush() {},
      openById() {
        return {
          getSheetByName(name) {
            if (name === 'Sleep Log') return sleepSheet;
            if (name === 'Deleted Backup') return backupSheet;
            return null;
          }
        };
      }
    },
    Utilities: {
      formatDate(date) { return date.toISOString().slice(0, 10); },
      parseDate(value, _timeZone, format) {
        return format === 'yyyy-MM-dd'
          ? new Date(`${value}T00:00:00Z`)
          : new Date(value);
      }
    }
  };
  vm.createContext(context);
  vm.runInContext(script, context);
  context.recordSyncChanges_ = () => {};
  context.recordSessionSyncChange_ = () => {};
  context.ensureDeletedBackupCleanupTrigger_ = () => {};
  context.getSessionsSheet_ = () => sessionsSheet;
  context.getSessionSegmentsSheet_ = () => segmentsSheet;
  context.backfillSessionSegments_ = () => {};
  context.readSessionRecords_ = () => records;
  context.readSessionSegments_ = () => segments
    .map(segment => ({ ...segment }))
    .sort((a, b) => a.startTime - b.startTime);
  context.sessionSegmentsFor_ = (items, sessionID) =>
    items.filter(item => item.sessionId === sessionID);
  context.sessionElapsedMilliseconds_ = (items) =>
    items.reduce((total, item) => total + (item.endTime - item.startTime), 0);

  return { context, record, records, segments, deletedRows, backupRows };
}

{
  const { context, segments, record, backupRows } = createIntervalDeletionHarness([
    ['2026-12-16T09:00:00.000Z', '2026-12-16T10:00:00.000Z']
  ]);
  const result = context.deleteCompletedSessionInterval_(
    'session-one',
    '2026-12-16T09:20:00.000Z',
    '2026-12-16T09:40:00.000Z'
  );

  assert.equal(segments.length, 2);
  assert.deepEqual(segments.map(segment => [
    segment.startTime.toISOString(),
    segment.endTime.toISOString()
  ]), [
    ['2026-12-16T09:00:00.000Z', '2026-12-16T09:20:00.000Z'],
    ['2026-12-16T09:40:00.000Z', '2026-12-16T10:00:00.000Z']
  ]);
  assert.equal(result.session.durationMinutes, 40);
  assert.equal(record.durationMinutes, 40);
  assert.equal(backupRows.length, 1);
  assert.equal(backupRows[0][2], 'Session Interval Deletion');
  const snapshot = JSON.parse(backupRows[0][4]);
  assert.equal(snapshot.session[0], 'session-one');
  assert.equal(snapshot.session[10], 60);
  assert.equal(snapshot.segments.length, 1);
  assert.deepEqual(snapshot.requestedInterval, {
    startTime: '2026-12-16T09:20:00.000Z',
    endTime: '2026-12-16T09:40:00.000Z'
  });
}

{
  const { context, segments, record } = createIntervalDeletionHarness([
    ['2026-12-16T09:00:00.000Z', '2026-12-16T10:00:00.000Z']
  ]);
  const result = context.deleteCompletedSessionInterval_(
    'session-one',
    '2026-12-16T09:00:00.000Z',
    '2026-12-16T09:20:00.000Z'
  );

  assert.equal(segments.length, 1);
  assert.equal(segments[0].startTime.toISOString(), '2026-12-16T09:20:00.000Z');
  assert.equal(segments[0].endTime.toISOString(), '2026-12-16T10:00:00.000Z');
  assert.equal(result.session.durationMinutes, 40);
  assert.equal(record.startTime.toISOString(), '2026-12-16T09:20:00.000Z');
}

{
  const { context, segments, record } = createIntervalDeletionHarness([
    ['2026-12-16T09:00:00.000Z', '2026-12-16T09:30:00.000Z'],
    ['2026-12-16T09:40:00.000Z', '2026-12-16T10:00:00.000Z']
  ]);
  const result = context.deleteCompletedSessionInterval_(
    'session-one',
    '2026-12-16T09:00:00.000Z',
    '2026-12-16T09:30:00.000Z'
  );

  assert.equal(segments.length, 1);
  assert.equal(segments[0].startTime.toISOString(), '2026-12-16T09:40:00.000Z');
  assert.equal(result.session.startTime, '2026-12-16T09:40:00.000Z');
  assert.equal(result.session.durationMinutes, 20);
  assert.equal(record.startTime.toISOString(), '2026-12-16T09:40:00.000Z');
}

{
  const { context, records, segments, deletedRows, backupRows } = createIntervalDeletionHarness([
    ['2026-12-16T09:00:00.000Z', '2026-12-16T10:00:00.000Z']
  ]);
  const result = context.deleteCompletedSessionInterval_(
    'session-one',
    '2026-12-16T09:00:00.000Z',
    '2026-12-16T10:00:00.000Z'
  );

  assert.equal(result.session, null);
  assert.equal(records.length, 0);
  assert.equal(segments.length, 0);
  assert.deepEqual(deletedRows, [['segment', 2, 1], ['session', 2, 1]]);
  assert.deepEqual(backupRows.map(row => row[2]), ['Sessions', 'Session Segments']);
}

{
  const { context, segments, record } = createIntervalDeletionHarness([
    ['2026-12-16T09:00:00.000Z', '2026-12-16T10:00:00.000Z']
  ]);
  const start = '2026-12-16T09:20:00.000Z';
  const end = '2026-12-16T09:40:00.000Z';
  context.deleteCompletedSessionInterval_('session-one', start, end);
  const retryResult = context.deleteCompletedSessionInterval_('session-one', start, end);

  assert.equal(segments.length, 2);
  assert.equal(retryResult.session.durationMinutes, 40);
  assert.equal(record.durationMinutes, 40);
}

{
  const { context, deletedRows } = createIntervalDeletionHarness(
    [['2026-12-16T09:00:00.000Z', '2026-12-16T10:00:00.000Z']],
    'Active'
  );

  assert.throws(
    () => context.deleteCompletedSessionInterval_(
      'session-one',
      '2026-12-16T09:20:00.000Z',
      '2026-12-16T09:40:00.000Z'
    ),
    /Only completed activity intervals can be deleted/
  );
  assert.deepEqual(deletedRows, []);
}
