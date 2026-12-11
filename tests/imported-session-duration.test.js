const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const script = fs.readFileSync(path.join(__dirname, '..', 'Sync.gs'), 'utf8');
const context = {};
vm.createContext(context);
vm.runInContext(script, context);

assert.equal(context.normalizeImportedSessionDuration_(1 + 0.0005, 60000), 1);
assert.equal(context.normalizeImportedSessionDuration_(0.75, 60000), 0.75);
assert.throws(
  () => context.normalizeImportedSessionDuration_(1.002, 60000),
  /session duration is invalid/
);
assert.throws(
  () => context.normalizeImportedSessionDuration_(-0.001, 60000),
  /session duration is invalid/
);

console.log('Imported session duration tests passed.');
