const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..');
const storeSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);
const viewSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'RecentlyDeletedViews.swift'),
  'utf8'
);
const dashboardSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const syncSource = fs.readFileSync(path.join(root, 'Sync.gs'), 'utf8');
const projectSource = fs.readFileSync(
  path.join(root, 'ios', 'project.yml'),
  'utf8'
);

assert.match(storeSource, /loadRecentlyDeletedSessions/);
assert.match(storeSource, /restoreRecentlyDeletedSessions/);
assert.match(storeSource, /permanentlyDeleteRecentlyDeletedSessions/);
assert.match(viewSource, /Chart\(dayCounts\)/);
assert.match(viewSource, /SwipeToDeleteRow/);
assert.match(viewSource, /SessionSelectionBar/);
assert.match(viewSource, /Delete permanently/);
assert.match(dashboardSource, /Button\("Undo"/);
assert.doesNotMatch(dashboardSource, /deletions queued/i);
assert.doesNotMatch(dashboardSource, /pendingDeletionCount/);
assert.match(storeSource, /var isDeletionStatusVisible: Bool/);
assert.match(syncSource, /case 'getDeletedSessions'/);
assert.match(syncSource, /case 'restoreDeletedSessions'/);
assert.match(syncSource, /case 'permanentlyDeleteDeletedSessions'/);
assert.match(projectSource, /App\/RecentlyDeletedViews\.swift/);

console.log('Recently deleted UI and API wiring tests passed.');
