const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const code = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');
const sync = fs.readFileSync(path.join(__dirname, '..', 'Sync.gs'), 'utf8');

function makeSheet(rows) {
  const reads = [];
  return {
    rows,
    reads,
    getLastRow() {
      return rows.length;
    },
    isSheetHidden() {
      return true;
    },
    getRange(row, column, rowCount, columnCount) {
      const range = {
        getValues() {
          reads.push({ row, column, rowCount, columnCount });
          return rows.slice(row - 1, row - 1 + rowCount).map(values =>
            Array.from({ length: columnCount }, (_, index) =>
              values[column - 1 + index] ?? ''
            )
          );
        },
        setValues(updated) {
          updated.forEach((values, rowIndex) => {
            const targetIndex = row - 1 + rowIndex;
            while (rows.length <= targetIndex) {
              rows.push([]);
            }
            values.forEach((value, columnIndex) => {
              rows[targetIndex][column - 1 + columnIndex] = value;
            });
          });
          return this;
        },
        createTextFinder(searchText) {
          const finder = {
            matchEntireCell() {
              return finder;
            },
            findAll() {
              const matches = [];
              for (let index = row - 1; index < row - 1 + rowCount; index += 1) {
                if (String(rows[index][column - 1] ?? '') === String(searchText)) {
                  matches.push({ getRow: () => index + 1 });
                }
              }
              return matches;
            }
          };
          return finder;
        }
      };
      return range;
    }
  };
}

function makeContext(changeRows, sessionRows, segmentRows, options = {}) {
  const properties = new Map([
    ['trackerSyncChangeTriggersInstalled', options.triggersInstalled === false ? '0' : '1']
  ]);
  if (options.activeSessionID) {
    properties.set('trackerActiveSessionId', options.activeSessionID);
  }
  const changesSheet = makeSheet([
    ['Revision', 'Timestamp', 'Session ID', 'Change Type'],
    ...changeRows
  ]);
  const sessionsSheet = makeSheet([[
    'Session ID', 'Activity', 'Category', 'Start Time', 'End Time',
    'Duration in Minutes', 'Date', 'Estimated Duration in Minutes',
    'Timer Mode', 'Estimated Duration in Seconds', 'Total Elapsed Minutes',
    'Tracked Time from Segments (Minutes)', 'Other Activities During Pauses (Minutes)',
    'Interruption Minutes', 'Over/Under Estimate (Minutes)', 'Task ID',
    'Estimate Changes in Session', 'Estimate Changes for Task',
    'Initial Estimated Duration in Seconds', 'Details',
    'Interruption Override in Seconds', 'Status'
  ], ...sessionRows]);
  const segmentsSheet = makeSheet([[
    'Session ID', 'Category', 'Segment Start', 'Segment End'
  ], ...segmentRows]);
  const spreadsheet = {
    insertSheet(name) {
      const sheet = makeSheet([]);
      sheet.hideSheet = () => {};
      spreadsheet[name] = sheet;
      return sheet;
    },
    getSheetByName(name) {
      if (spreadsheet[name]) {
        return spreadsheet[name];
      }
      return {
        'Sync Changes': changesSheet,
        Sessions: sessionsSheet,
        'Session Segments': segmentsSheet
      }[name] || null;
    }
  };
  const context = {
    PropertiesService: {
      getScriptProperties() {
        return {
          getProperty(key) { return properties.get(key) || null; },
          setProperty(key, value) { properties.set(key, value); },
          deleteProperty(key) { properties.delete(key); }
        };
      }
    },
    ScriptApp: {
      getProjectTriggers() {
        return options.triggersInstalled === false
          ? []
          : [
              { getHandlerFunction: () => 'handleTrackerSheetEdit_' },
              { getHandlerFunction: () => 'handleTrackerSheetChange_' }
            ];
      }
    },
    SpreadsheetApp: {
      openById() { return spreadsheet; },
      flush() {}
    }
  };
  vm.createContext(context);
  vm.runInContext(code, context);
  vm.runInContext(sync, context);
  context.getConfiguredCategories_ = () => ['Business', 'Sleep'];
  context.readSleepRecords_ = () => [];
  context.getPersonalCategories_ = (_records, categories) => categories;
  context.toSessionObject_ = (record, segments) => ({
    id: record.id,
    status: record.status,
    segments
  });
  context.sessionSegmentsFor_ = (segments, sessionID) =>
    segments.filter(segment => segment.sessionId === sessionID);
  context.validateSessionId_ = () => {};
  return { context, changesSheet, sessionsSheet, segmentsSheet };
}

const sessionID = '6bd253e7-5f95-4ae3-9bc5-e169946c1f9a';
const start = new Date('2026-12-18T08:00:00Z');
const end = new Date('2026-12-18T08:20:00Z');
const sessionRow = [
  sessionID, 'Writing', 'Business', start, end, 20, '2026-12-18',
  '', 'stopwatch', '', '', '', '', '', '', sessionID, 0, 0, '', '', 'Completed'
];
const segmentRow = [sessionID, 'Business', start, end];

{
  const { context, sessionsSheet } = makeContext(
    [[1, start, sessionID, 'upsert']],
    [sessionRow],
    [segmentRow]
  );
  const delta = context.getSyncDelta_(0, []);

  assert.equal(delta.isFullSnapshot, false);
  assert.equal(delta.syncRevision, 1);
  assert.deepEqual(
    JSON.parse(JSON.stringify(delta.sessions.map(session => session.id))),
    [sessionID]
  );
  assert.deepEqual(JSON.parse(JSON.stringify(delta.deletedSessionIDs)), []);
  assert.ok(
    sessionsSheet.reads.every(read => read.rowCount === 1 || read.row === 1),
    'the delta fetch reads only the changed session row, not the full session range'
  );
}

{
  const { context, sessionsSheet } = makeContext(
    [[1, start, sessionID, 'full']],
    [sessionRow],
    [segmentRow]
  );
  assert.equal(context.getSyncDelta_(0, []), null);
  assert.equal(sessionsSheet.reads.length, 0, 'full markers request a full-snapshot fallback');
}

{
  const { context, changesSheet } = makeContext(
    [[1, start, sessionID, 'upsert']],
    [sessionRow],
    [segmentRow]
  );
  context.recordSyncChanges_([{ sessionID, type: 'delete' }]);
  assert.equal(changesSheet.rows[2][0], 2);
  const delta = context.getSyncDelta_(1, []);

  assert.equal(delta.isFullSnapshot, false);
  assert.deepEqual(JSON.parse(JSON.stringify(delta.sessions)), []);
  assert.deepEqual(
    JSON.parse(JSON.stringify(delta.deletedSessionIDs)),
    [sessionID]
  );
}

{
  const { context } = makeContext(
    [[1, start, sessionID, 'upsert']],
    [sessionRow],
    [segmentRow],
    { triggersInstalled: false }
  );
  assert.equal(context.getSyncDelta_(0, []), null);
}

console.log('Incremental sync tests passed.');
