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

assert.match(persistence, /sleepHistoryCacheKey/);
assert.match(persistence, /recentlyDeletedCacheKey/);
assert.match(store, /TimerPersistence\.loadSleepHistoryCache\(\)/);
assert.match(store, /TimerPersistence\.loadRecentlyDeletedCache\(\)/);
assert.match(store, /TimerPersistence\.saveSleepHistoryCache/);
assert.match(store, /TimerPersistence\.saveRecentlyDeletedCache/);
assert.match(client, /struct DeletedCloudSession: Codable/);
assert.match(client, /struct CloudSleepRecord: Codable/);

console.log('Page-load cache tests passed.');
