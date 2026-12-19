const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const script = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');

{
  const rows = [
    [
      'session-one', 'Draft', 'Business', new Date('2026-12-16T08:00:00Z'),
      new Date('2026-12-16T08:20:00Z'), 20, '2026-12-16', '', 'stopwatch',
      '', '', '', '', '', '', ''
    ],
    [
      'session-two', 'Draft', 'Business', new Date('2026-12-16T09:00:00Z'),
      new Date('2026-12-16T09:15:00Z'), 15, '2026-12-16', '', 'stopwatch',
      '', '', '', '', '', '', 'task-one'
    ]
  ];
  const headers = [
    'Session ID', 'Activity', 'Category', 'Start Time', 'End Time',
    'Duration in Minutes', 'Date', 'Estimated Duration in Minutes',
    'Timer Mode', 'Estimated Duration in Seconds', 'Total Elapsed Minutes',
    'Tracked Time from Segments (Minutes)', 'Other Activities During Pauses (Minutes)',
    'Interruption Minutes', 'Over/Under Estimate (Minutes)', 'Task ID'
  ];
  const sheet = {
    getLastColumn() { return headers.length; },
    getLastRow() { return rows.length + 1; },
    getRange(row, column, rowCount, columnCount) {
      if (typeof row === 'string') {
        return { setNumberFormat() {} };
      }
      return {
        getValues() {
          const source = row === 1 ? [headers] : rows.slice(row - 2, row - 2 + rowCount);
          return source.map(values =>
            Array.from({ length: columnCount }, (_, index) => values[column - 1 + index] ?? '')
          );
        },
        setValues(values) {
          values.forEach((valueRow, index) => {
            const target = row === 1 ? headers : rows[row - 2 + index];
            valueRow.forEach((value, valueIndex) => {
              target[column - 1 + valueIndex] = value;
            });
          });
        },
        setFormulas() { return this; },
        setNumberFormat() { return this; },
        setFontWeight() { return this; },
        setBackground() { return this; }
      };
    },
    setColumnWidth() {}
  };
  const context = {
    Utilities: {
      parseDate(value, _timeZone, format) {
        return format === 'yyyy-MM-dd'
          ? new Date(`${value}T00:00:00Z`)
          : new Date(value);
      }
    },
    SpreadsheetApp: {
      openById() {
        return { getSheetByName() { return sheet; } };
      }
    }
  };
  vm.createContext(context);
  vm.runInContext(script, context);
  context.writeSessionCalculatedFormulas_ = () => {};

  context.getSessionsSheet_();

  assert.equal(rows[0][15], 'session-one');
  assert.equal(rows[1][15], 'task-one');
  const records = context.readSessionRecords_(sheet, []);
  assert.deepEqual(
    JSON.parse(JSON.stringify(records.map(record => record.taskId))),
    ['session-one', 'task-one']
  );
  rows.push(rows[0].slice());
  const deduplicatedRecords = context.readSessionRecords_(sheet, []);
  assert.equal(deduplicatedRecords.length, 2);
  assert.deepEqual(
    JSON.parse(JSON.stringify(deduplicatedRecords[0].duplicateRowNumbers)),
    [2, 4]
  );
  rows[2][1] = 'Conflicting copy';
  assert.throws(
    () => context.readSessionRecords_(sheet, []),
    /conflicting duplicate Session ID "session-one"/
  );
}

{
  const sessionRows = [];
  const segmentRows = [];
  const sessionsSheet = {
    appendRow(row) { sessionRows.push(row); },
    getLastRow() { return sessionRows.length + 1; },
    getRange() { return { setNumberFormat() {} }; }
  };
  const segmentsSheet = {
    appendRow(row) { segmentRows.push(row); },
    getLastRow() { return segmentRows.length + 1; },
    getRange() { return { setNumberFormat() {} }; }
  };
  const context = {
    LockService: {
      getScriptLock() {
        return { waitLock() {}, releaseLock() {} };
      }
    },
    SpreadsheetApp: { flush() {} },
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
  context.recordSessionSyncChange_ = () => {};
  context.getSessionsSheet_ = () => sessionsSheet;
  context.getSessionSegmentsSheet_ = () => segmentsSheet;
  context.backfillSessionSegments_ = () => {};
  context.readSessionSegments_ = () => [];
  context.sessionSegmentsFor_ = () => [];
  context.writeSessionCalculatedFormulas_ = () => {};
  context.validateSessionInput_ = payload => ({
    activity: payload.activity,
    category: payload.category,
    timerMode: 'stopwatch',
    estimatedDurationMinutes: payload.estimatedDurationMinutes ?? null,
    estimatedDurationSeconds: payload.estimatedDurationSeconds ?? null
  });
  context.parseClientTimestamp_ = value => new Date(value);
  context.validateClientTimestampNotInFuture_ = () => {};
  context.estimatedSecondsForRecord_ = record =>
    record.estimatedDurationSeconds === '' ? null : Number(record.estimatedDurationSeconds);
  context.toSessionObject_ = record => record;
  context.readSessionRecords_ = () => sessionRows.map((row, index) => ({
    rowNumber: index + 2,
    id: row[0],
    activity: row[1],
    category: row[2],
    startTime: row[3],
    endTime: row[4],
    durationMinutes: row[5],
    estimatedDurationMinutes: row[7],
    timerMode: row[8],
    estimatedDurationSeconds: row[9],
    taskId: row[15],
    sessionEstimateChangeCount: row[16] || 0,
    taskEstimateChangeCount: row[17] || 0,
    status: row[4] ? 'Completed' : 'Active'
  }));

  const firstSession = {
    sessionId: 'session-one',
    taskId: 'task-one',
    activity: 'Draft',
    category: 'Business',
    estimatedDurationSeconds: 1200,
    startTime: '2026-12-16T08:00:00Z'
  };
  context.startSession_(firstSession);
  assert.equal(sessionRows.length, 1);
  assert.equal(sessionRows[0][0], 'session-one');
  assert.equal(sessionRows[0][15], 'task-one');
  assert.equal(sessionRows[0][16], 0);
  assert.equal(sessionRows[0][17], 0);
  assert.equal(sessionRows[0][18], 1200);

  sessionRows[0][4] = new Date('2026-12-16T08:20:00Z');
  sessionRows[0][5] = 20;
  sessionRows[0][16] = 2;
  context.startSession_(firstSession);
  assert.equal(sessionRows.length, 1);

  context.startSession_({
    ...firstSession,
    sessionId: 'session-two',
    startTime: '2026-12-16T09:00:00Z'
  });
  assert.equal(sessionRows.length, 2);
  assert.notEqual(sessionRows[0][0], sessionRows[1][0]);
  assert.equal(sessionRows[0][15], sessionRows[1][15]);
  assert.equal(sessionRows[1][16], 0);
  assert.equal(sessionRows[1][17], 2);
  assert.equal(segmentRows.length, 2);

  assert.throws(
    () => context.startSession_({ ...firstSession, taskId: 'task-other' }),
    /different session/
  );
  assert.equal(sessionRows.length, 2);
}

{
  const sessionRows = [];
  const segmentRows = [];
  const sessionsSheet = {
    appendRow(row) { sessionRows.push(row); },
    getLastRow() { return sessionRows.length + 1; },
    getRange() { return { setNumberFormat() {} }; }
  };
  const segmentsSheet = {
    getLastRow() { return segmentRows.length + 1; },
    getRange() {
      return {
        setValues(rows) { segmentRows.push(...rows); return this; },
        setNumberFormat() { return this; }
      };
    }
  };
  const context = {
    LockService: {
      getScriptLock() {
        return { waitLock() {}, releaseLock() {} };
      }
    },
    SpreadsheetApp: { flush() {} },
    Utilities: {
      formatDate() { return '2026-12-16'; },
      parseDate(value, _timeZone, format) {
        return format === 'yyyy-MM-dd'
          ? new Date(`${value}T00:00:00Z`)
          : new Date(value);
      }
    }
  };
  vm.createContext(context);
  vm.runInContext(script, context);
  vm.runInContext(fs.readFileSync(path.join(__dirname, '..', 'Sync.gs'), 'utf8'), context);
  context.recordSessionSyncChange_ = () => {};
  context.getSessionsSheet_ = () => sessionsSheet;
  context.getSessionSegmentsSheet_ = () => segmentsSheet;
  context.backfillSessionSegments_ = () => {};
  context.readSessionSegments_ = () => [];
  context.readSessionRecords_ = () => [];
  context.writeSessionCalculatedFormulas_ = () => {};
  context.validateSessionInput_ = payload => ({
    activity: payload.activity,
    category: payload.category,
    timerMode: 'stopwatch',
    estimatedDurationMinutes: null,
    estimatedDurationSeconds: null
  });
  context.parseClientTimestamp_ = value => new Date(value);
  context.validateClientTimestampNotInFuture_ = () => {};
  context.syncCompletedSleepRecord_ = () => {};
  context.toSessionObject_ = record => record;

  context.importCompletedSession_({
    sessionId: 'session-imported',
    taskId: 'task-shared',
    activity: 'Draft',
    category: 'Business',
    startTime: '2026-12-16T08:00:00Z',
    endTime: '2026-12-16T08:20:00Z',
    durationMinutes: 20,
    sessionEstimateChangeCount: 2,
    segments: [{
      startTime: '2026-12-16T08:00:00Z',
      endTime: '2026-12-16T08:20:00Z'
    }]
  });

  assert.equal(sessionRows.length, 1);
  assert.equal(sessionRows[0][0], 'session-imported');
  assert.equal(sessionRows[0][15], 'task-shared');
  assert.equal(sessionRows[0][16], 2);
  assert.equal(sessionRows[0][17], 2);
  assert.equal(segmentRows.length, 1);
  assert.equal(segmentRows[0][0], 'session-imported');
}

console.log('Task session history tests passed.');
