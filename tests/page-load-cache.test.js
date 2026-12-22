const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const store = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);
const persistence = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'Shared', 'TimerSession.swift'),
  'utf8'
);
const client = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'GoogleAppsScriptClient.swift'),
  'utf8'
);

assert.doesNotMatch(persistence, /CloudSleepRecord|DeletedCloudSession/);
assert.match(client, /enum TimerCloudCache/);
assert.match(client, /sleepHistoryCacheKey/);
assert.match(client, /recentlyDeletedCacheKey/);
assert.match(store, /TimerCloudCache\.loadSleepHistory\(\)/);
assert.match(store, /TimerCloudCache\.loadRecentlyDeleted\(\)/);
assert.match(store, /TimerCloudCache\.saveSleepHistory/);
assert.match(store, /TimerCloudCache\.saveRecentlyDeleted/);
assert.match(client, /struct DeletedCloudSession: Codable/);
assert.match(client, /struct CloudSleepRecord: Codable/);

console.log('Page-load cache tests passed.');
