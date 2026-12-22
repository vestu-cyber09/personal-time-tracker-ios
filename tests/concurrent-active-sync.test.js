const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const store = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);

assert.match(store, /remoteActive\.id != action\.sessionID[\s\S]*continue/);
assert.match(store, /session\.endedAt != nil[\s\S]*continue/);
assert.doesNotMatch(store, /throw GoogleAppsScriptClientError\.rejected\(\s*"Another session is active in your Google Sheet\. Stop or sync that timer before continuing\."/);
assert.match(store, /Sync continuing: other completed changes are synced separately/);
assert.match(store, /deferredSessionIDs/);
assert.match(store, /isMissingSessionError\(error\)/);
assert.match(store, /cloudData\.deletedSessionIDs\.contains\(action\.sessionID\)/);
assert.match(store, /importCompletedSession\(\s*session,\s*idToken: idToken/);
assert.match(store, /changes for \\\(pendingActionResult\.deferredSessionIDs\.count\)/);
assert.match(store, /waiting for their session state to be reconciled/);
assert.match(store, /loadedCloudSessions\.removeAll/);

console.log('Concurrent active sync tests passed.');
