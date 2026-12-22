const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '..');
const codeSource = fs.readFileSync(path.join(root, 'Code.gs'), 'utf8');
const syncSource = fs.readFileSync(path.join(root, 'Sync.gs'), 'utf8');
const storeSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);
const clientSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'GoogleAppsScriptClient.swift'),
  'utf8'
);
const context = {};
vm.createContext(context);
vm.runInContext(syncSource, context);

const sessions = Array.from({ length: 27 }, (_, index) => ({
  id: `session-${index}`,
  startTime: new Date(Date.UTC(2026, 11, 27 - index)).toISOString(),
  status: 'Completed'
}));
const sleepRecords = Array.from({ length: 27 }, (_, index) => ({
  id: `sleep-${index}`,
  wakeUpDate: `2026-12-${String(27 - index).padStart(2, '0')}`,
  wakeUpTime: '07:00',
  sessionId: `session-${index}`
}));
context.getTimerAppData_ = (_revision, _requestedIDs, includeSleepRecords) => ({
  isFullSnapshot: true,
  sessions,
  sleepRecords: includeSleepRecords === false ? [] : sleepRecords,
  includesSleepRecords: includeSleepRecords !== false,
  activeSession: null,
  categories: [],
  deletedSessionIDs: [],
  productiveCategories: [],
  unproductiveCategories: [],
  personalCategories: [],
  serverTime: new Date().toISOString(),
  syncRevision: 7
});
context.readSleepRecords_ = () => sleepRecords.slice();
context.getDeletedSessions_ = () => ({
  sessions: [],
  nextOffset: null,
  totalCount: 0,
  serverTime: new Date().toISOString()
});

const bootstrap = context.getTimerAppBootstrap_(['session-26']);
assert.equal(bootstrap.isFullSnapshot, false);
assert.equal(bootstrap.includesSleepRecords, true);
assert.equal(bootstrap.sleepRecords.length, 25);
assert.equal(bootstrap.nextSleepOffset, 25);
assert.equal(bootstrap.recentlyDeletedTotalCount, 0);
assert.deepEqual(bootstrap.recentlyDeletedSessions, []);
assert.equal(bootstrap.recentlyDeletedNextOffset, null);
assert.equal(bootstrap.nextSessionOffset, 25);
assert.equal(bootstrap.sessionHistoryTotalCount, 27);
assert.equal(bootstrap.sessions.length, 26);
assert.equal(bootstrap.sessions[0].id, 'session-0');
assert.equal(bootstrap.sessions[bootstrap.sessions.length - 1].id, 'session-26');

const sessionPage = context.getSessionHistoryPage_(25);
assert.deepEqual(
  JSON.parse(JSON.stringify(sessionPage.sessions.map(session => session.id))),
  ['session-25', 'session-26']
);
assert.equal(sessionPage.nextOffset, null);
assert.throws(() => context.getSessionHistoryPage_(-1), /offset is invalid/);

context.getTimerAppData_ = () => {
  throw new Error('Sleep pagination must not load the full timer snapshot.');
};
context.readSleepRecords_ = () => sleepRecords.slice().reverse();

const sleepPage = context.getSleepHistoryPage_(0);
assert.equal(sleepPage.sleepRecords.length, 25);
assert.equal(sleepPage.sleepRecords[0].wakeUpDate, '2026-12-27');
assert.equal(sleepPage.nextOffset, 25);
assert.throws(() => context.getSleepHistoryPage_(1.5), /offset is invalid/);

assert.match(syncSource, /case 'getTimerAppBootstrap'/);
assert.match(syncSource, /case 'getSessionHistoryPage'/);
assert.match(syncSource, /case 'getSleepHistoryPage'/);
assert.match(syncSource, /getTimerAppData_\(parameters\[0\], parameters\[1\], parameters\[2\]\)/);
assert.match(syncSource, /sleepRecords: sleepPage/);
assert.match(syncSource, /includesSleepRecords: true/);
assert.match(syncSource, /nextSleepOffset/);
assert.match(syncSource, /getDeletedSessions_\(_0\)|getDeletedSessions_\(0\)/);
assert.match(syncSource, /recentlyDeletedSessions: deletedPage\.sessions/);
assert.match(codeSource, /totalCount: sessions\.length/);
assert.match(storeSource, /action: "getTimerAppBootstrap"/);
assert.match(storeSource, /action: "getSessionHistoryPage"/);
assert.match(storeSource, /action: "getSleepHistoryPage"/);
assert.match(storeSource, /loadedSessions\.forEach \{ sessionsByID\[\$0\.id\] = \$0 \}/);
assert.match(clientSource, /struct SessionHistoryPageData/);
assert.match(clientSource, /struct SleepHistoryPageData/);

console.log('Lazy backend loading tests passed.');
