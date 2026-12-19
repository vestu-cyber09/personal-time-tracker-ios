const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);
const foregroundSyncStart = source.indexOf('    func setAppIsForeground(');
const foregroundSyncEnd = source.indexOf('    func signIn()', foregroundSyncStart);
assert.notEqual(foregroundSyncStart, -1, 'Foreground sync lifecycle should exist.');
assert.notEqual(foregroundSyncEnd, -1, 'Sign-in should follow foreground sync lifecycle.');

const foregroundSync = source.slice(foregroundSyncStart, foregroundSyncEnd);
assert.match(foregroundSync, /lastForegroundSyncAt = Date\(\)/);
assert.match(foregroundSync, /timeIntervalSince\(self\.lastForegroundSyncAt\) >= 120/);
assert.match(foregroundSync, /await self\.synchronize\(\)/);
assert.match(foregroundSync, /await self\.syncActiveSessionDuration\(\)/);
assert.match(foregroundSync, /foregroundSyncTask\?\.cancel\(\)/);

console.log('Automatic foreground sync tests passed.');
