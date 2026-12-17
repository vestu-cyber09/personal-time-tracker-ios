const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);

const fiveSecondWindows = source.match(
  /now\.addingTimeInterval\(5\)/g
) || [];
assert.equal(fiveSecondWindows.length, 2);
assert.equal(source.includes('Date().addingTimeInterval(3)'), false);
assert.equal((source.match(/resetDeletionUndoWindow\(/g) || []).length, 3);
assert.match(source, /guard isUndoable, request\.executeAfter > now else \{ return request \}/);
assert.match(
  source,
  /func undoPendingSessionDeletion\(\) \{[\s\S]*?let now = Date\(\)[\s\S]*?refreshDeletionUndoAvailability\(at: now\)[\s\S]*?guard request\.executeAfter > now else \{ return false \}/
);
assert.match(source, /func dismissDeletionStatus\(\)[\s\S]*executeAfter = now/);
assert.match(source, /startSessionDeletionWorkerIfNeeded\(\)/);

console.log('Deletion undo timing tests passed.');
