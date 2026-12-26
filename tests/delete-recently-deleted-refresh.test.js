const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);

const deleteMethodStart = source.indexOf(
  '    func deleteSessions(_ sessionIDs: Set<String>) async -> Bool {'
);
const deleteMethodEnd = source.indexOf(
  '    private func deleteSessionInterval(',
  deleteMethodStart
);

assert.notEqual(deleteMethodStart, -1);
assert.notEqual(deleteMethodEnd, -1);
assert.match(
  source.slice(deleteMethodStart, deleteMethodEnd),
  /await reloadRecentlyDeletedSessions\(\)/,
  'A successful session deletion should reload Recently Deleted.'
);

const reloadMethodStart = source.indexOf(
  '    private func reloadRecentlyDeletedSessions() async {'
);
const reloadMethodEnd = source.indexOf(
  '    func loadSleepHistoryIfNeeded()',
  reloadMethodStart
);

assert.notEqual(reloadMethodStart, -1);
assert.notEqual(reloadMethodEnd, -1);
assert.doesNotMatch(
  source.slice(reloadMethodStart, reloadMethodEnd),
  /recentlyDeletedTotalCount\s*=\s*0/,
  'Refreshing Recently Deleted should keep the last known count until the response arrives.'
);

console.log('Delete Recently Deleted refresh test passed.');
