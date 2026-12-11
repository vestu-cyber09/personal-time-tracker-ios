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
