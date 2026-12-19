const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const appRoot = path.join(__dirname, '..');
const codeScript = fs.readFileSync(path.join(appRoot, 'Code.gs'), 'utf8');
const syncScript = fs.readFileSync(path.join(appRoot, 'Sync.gs'), 'utf8');
const timerSessionSource = fs.readFileSync(
  path.join(appRoot, 'ios', 'Shared', 'TimerSession.swift'),
  'utf8'
);
const timerStoreSource = fs.readFileSync(
  path.join(appRoot, 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);
const timerViewSource = fs.readFileSync(
  path.join(appRoot, 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

function makeSheet(headers, dataRows) {
  const rows = [headers.slice(), ...dataRows.map(row => row.slice())];
  return {
    rows,
    getLastRow() {
      return rows.length;
    },
    getLastColumn() {
      return Math.max(...rows.map(row => row.length));
    },
    getRange(row, column, rowCount, columnCount) {
      if (typeof row === 'string') {
        return { setNumberFormat() {} };
      }
      const range = {
        getValues() {
          return rows.slice(row - 1, row - 1 + rowCount).map(values =>
            Array.from({ length: columnCount }, (_, index) =>
              values[column - 1 + index] ?? ''
            )
          );
        },
        setValues(values) {
          values.forEach((valueRow, rowIndex) => {
            const target = rows[row - 1 + rowIndex];
            valueRow.forEach((value, columnIndex) => {
              target[column - 1 + columnIndex] = value;
            });
          });
          return range;
        },
        setValue(value) {
          rows[row - 1][column - 1] = value;
          return range;
        },
        setNumberFormat() { return range; },
        setFontWeight() { return range; },
        setBackground() { return range; },
        setFormula() { return range; },
        setFormulas() { return range; }
      };
      return range;
    },
    setColumnWidth() {}
  };
}

function loadAppsScript(sheet) {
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
      },
      flush() {}
    },
    LockService: {
      getScriptLock() {
        return { waitLock() {}, releaseLock() {} };
      }
    }
  };
  vm.createContext(context);
  vm.runInContext(codeScript, context);
  context.recordSessionSyncChange_ = () => {};
  context.writeSessionCalculatedFormulas_ = () => {};
  return context;
}

{
  const legacyHeaders = [
    'Session ID', 'Activity', 'Category', 'Start Time', 'End Time',
    'Duration in Minutes', 'Date', 'Estimated Duration in Minutes',
    'Timer Mode', 'Estimated Duration in Seconds', 'Total Elapsed Minutes',
    'Tracked Time from Segments (Minutes)', 'Other Activities During Pauses (Minutes)',
    'Interruption Minutes', 'Over/Under Estimate (Minutes)', 'Task ID'
  ];
  const sessionId = 'c0c50fe4-7058-46a1-88c4-5c3860cc64a2';
  const taskId = '06dc2306-a2fc-433b-ab15-cae5711e734f';
  const row = [
    sessionId, 'Draft', 'Business', new Date('2026-12-16T08:00:00Z'),
    new Date('2026-12-16T08:20:00Z'), 20, '2026-12-16', '', 'stopwatch',
    '', '', '', '', '', '', taskId
  ];
  const sheet = makeSheet(legacyHeaders, [row]);
  const context = loadAppsScript(sheet);

  context.getSessionsSheet_();

  assert.equal(sheet.rows[0][16], 'Estimate Changes in Session');
  assert.equal(sheet.rows[0][17], 'Estimate Changes for Task');
  assert.equal(sheet.rows[0][18], 'Initial Estimated Duration in Seconds');
  assert.equal(sheet.rows[1][16], 0);
  assert.equal(sheet.rows[1][17], 0);
}

{
  const headers = [
    'Session ID', 'Activity', 'Category', 'Start Time', 'End Time',
    'Duration in Minutes', 'Date', 'Estimated Duration in Minutes',
    'Timer Mode', 'Estimated Duration in Seconds', 'Total Elapsed Minutes',
    'Tracked Time from Segments (Minutes)', 'Other Activities During Pauses (Minutes)',
    'Interruption Minutes', 'Over/Under Estimate (Minutes)', 'Task ID',
    'Estimate Changes in Session', 'Estimate Changes for Task'
  ];
  const taskA = '06dc2306-a2fc-433b-ab15-cae5711e734f';
  const taskB = '5f75d9a8-d0cb-40ce-bd93-2be0cf0f1a4e';
  const sessionA1 = 'c0c50fe4-7058-46a1-88c4-5c3860cc64a2';
  const sessionA2 = 'd40f36dd-8934-4d1f-84de-88cdf8c08a1f';
  const sessionB = '893bc7d7-dd47-4ee7-9201-80fdb4d063b5';
  const makeCompletedRow = (id, taskId, seconds, sessionCount, taskCount) => [
    id, 'Draft', 'Business', new Date('2026-12-16T08:00:00Z'),
    new Date('2026-12-16T08:20:00Z'), 20, '2026-12-16',
    seconds === null ? '' : Math.floor(seconds / 60), 'stopwatch',
    seconds === null ? '' : seconds, '', '', '', '', '', taskId,
    sessionCount, taskCount
  ];
  const sheet = makeSheet(headers, [
    makeCompletedRow(sessionA1, taskA, 1800, 1, 3),
    makeCompletedRow(sessionA2, taskA, 3600, 2, 3),
    makeCompletedRow(sessionB, taskB, null, 0, 0)
  ]);
  const context = loadAppsScript(sheet);
  context.getSessionsSheet_ = () => sheet;
  context.getSessionSegmentsSheet_ = () => ({});
  context.backfillSessionSegments_ = () => {};
  context.readSessionSegments_ = () => [];
  context.sessionSegmentsFor_ = () => [];
  context.validateSessionId_ = () => {};
  context.toSessionObject_ = record => record;

  context.updateSessionEstimate_(sessionA1, 1800);
  assert.equal(sheet.rows[1][16], 1, 'saving the same estimate does not increment');
  assert.equal(sheet.rows[1][17], 3, 'saving the same estimate leaves the task total unchanged');

  context.updateSessionEstimate_(sessionA1, 2700);
  assert.equal(sheet.rows[1][16], 2, 'a changed estimate increments its session count');
  assert.equal(sheet.rows[1][17], 4, 'the task total sums session counts');
  assert.equal(sheet.rows[2][17], 4, 'the task total is consistent on every task row');

  context.updateSessionEstimate_(sessionB, 1200);
  assert.equal(sheet.rows[3][16], 0, 'the first estimate is the baseline');
  assert.equal(sheet.rows[3][17], 0, 'the first estimate leaves the task total at zero');
  context.updateSessionEstimate_(sessionB, 1800);
  assert.equal(sheet.rows[3][16], 1, 'a later estimate change increments from baseline');
  assert.equal(sheet.rows[3][17], 1);
  assert.equal(sheet.rows[3][18], 1200, 'the first estimate is retained as the baseline');
}

{
  const rows = [
    ['session-a1', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 'task-a', 1, 3],
    ['session-a2', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 'task-a', 2, 3],
    ['session-b', '', '', '', '', '', '', '', '', '', '', '', '', '', '', 'task-b', 0, 0]
  ];
  const writes = [];
  const sheet = {
    getRange(row, column, rowCount, columnCount) {
      return {
        getValues() {
          return rows.slice(row - 2, row - 2 + rowCount).map(values =>
            Array.from({ length: columnCount }, (_, index) =>
              values[column - 1 + index] ?? ''
            )
          );
        },
        setValues(values) {
          writes.push({ row, column, rowCount, columnCount, values });
          values.forEach((valueRow, rowIndex) => {
            valueRow.forEach((value, columnIndex) => {
              rows[row - 2 + rowIndex][column - 1 + columnIndex] = value;
            });
          });
          return this;
        },
        setNumberFormat() { return this; }
      };
    }
  };
  const context = loadAppsScript(sheet);

  context.ensureSessionEstimateChangeCounts_(sheet, rows.length + 1);
  assert.equal(writes.length, 0, 'unchanged estimate counts are not rewritten');

  rows[1][17] = 9;
  context.ensureSessionEstimateChangeCounts_(sheet, rows.length + 1);
  assert.deepEqual(
    writes.map(({ row, column, rowCount, columnCount }) => ({
      row, column, rowCount, columnCount
    })),
    [{ row: 3, column: 17, rowCount: 1, columnCount: 2 }],
    'only the session with a stale task total is updated'
  );
}

assert.match(timerSessionSource, /decodeIfPresent\(Int\.self, forKey: \.sessionEstimateChangeCount\)\s*\?\?\s*0/);
assert.match(timerSessionSource, /decodeIfPresent\(Int\.self, forKey: \.taskEstimateChangeCount\)\s*\?\?\s*0/);
assert.match(timerStoreSource, /case \.updateEstimate:/);
assert.match(timerStoreSource, /"sessionEstimateChangeCount": session\.sessionEstimateChangeCount/);
assert.match(timerStoreSource, /"initialEstimatedDurationSeconds": session\.initialEstimatedDurationSeconds/);
assert.match(timerSessionSource, /initialEstimatedDurationSeconds/);
assert.match(timerStoreSource, /\.filter \{\s*\$0\.taskIdentifier == session\.taskIdentifier && \$0\.id != session\.id\s*\}/);
assert.match(timerStoreSource, /action\.type != \.updateEstimate/);
assert.match(syncScript, /case 'updateSessionEstimate':\s*result = updateSessionEstimate_\(/);

const activeEditorStart = timerViewSource.indexOf('private func activeEstimateEditor(for session: TrackedSession)');
const activeEditorEnd = timerViewSource.indexOf('private func prepareActiveEstimateEditor', activeEditorStart);
const activeEditorSource = timerViewSource.slice(activeEditorStart, activeEditorEnd);
const saveActionStart = timerViewSource.indexOf('private func finishActiveEstimateSelection()');
const saveActionEnd = timerViewSource.indexOf('private func clearEstimateSelection()', saveActionStart);
const saveActionSource = timerViewSource.slice(saveActionStart, saveActionEnd);
assert.match(activeEditorSource, /Estimate changes for this task/);
assert.doesNotMatch(saveActionSource, /isActiveEstimateDetailsPresented\s*=\s*false/);

console.log('Estimate change count tests passed.');
