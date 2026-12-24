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

console.log('Delete Recently Deleted refresh test passed.');
