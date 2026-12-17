const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);

const fiveSecondWindows = source.match(
  /Date\(\)\.addingTimeInterval\(5\)/g
) || [];
assert.equal(fiveSecondWindows.length, 2);
assert.equal(source.includes('Date().addingTimeInterval(3)'), false);
assert.match(source, /func dismissDeletionStatus\(\)[\s\S]*executeAfter = now/);
assert.match(source, /startSessionDeletionWorkerIfNeeded\(\)/);

console.log('Deletion undo timing tests passed.');
