const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const code = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');
const sync = fs.readFileSync(path.join(__dirname, '..', 'Sync.gs'), 'utf8');
const timerStore = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);

function makeContext(record) {
  const startedAt = new Date(Date.now() - 2 * 60_000);
  const segments = [{ sessionId: record.id, startTime: startedAt, endTime: null }];
  const writes = [];
  const triggers = [];
  const lockCalls = [];
  const sessionsSheet = {
    getRange(row, column) {
      return {
        setValue(value) {
          writes.push({ row, column, value });
          return this;
        },
        setNumberFormat(format) {
          writes.push({ row, column, format });
          return this;
        }
      };
    }
  };
  const context = {
    LockService: {
      getScriptLock() {
        return {
          waitLock(timeout) { lockCalls.push(['wait', timeout]); },
          releaseLock() { lockCalls.push(['release']); }
        };
      }
    },
    SpreadsheetApp: { flush() {} },
    ScriptApp: {
      getProjectTriggers() { return triggers; },
      newTrigger(handler) {
        const trigger = {
          handler,
          everyMinutes: null,
          getHandlerFunction() { return this.handler; },
          timeBased() { return this; },
          everyMinutes(minutes) {
            this.everyMinutes = minutes;
            return this;
          },
          create() { triggers.push(this); }
        };
        return trigger;
      }
    }
  };
  vm.createContext(context);
  vm.runInContext(code, context);
  vm.runInContext(sync, context);
  context.getSessionsSheet_ = () => sessionsSheet;
  context.getSessionSegmentsSheet_ = skipNormalization => {
    assert.equal(skipNormalization, true);
    return {};
  };
  context.backfillSessionSegments_ = () => {};
  context.readSessionSegments_ = () => segments;
  context.readSessionRecords_ = () => [record];
  context.sessionSegmentsFor_ = (items, sessionId) =>
    items.filter(item => item.sessionId === sessionId);
  context.toSessionObject_ = item => ({
    id: item.id,
    status: item.status,
    durationMinutes: item.durationMinutes
  });
  return { context, writes, triggers, lockCalls, startedAt };
}

{
  const record = {
    id: 'session-refresh-1',
    rowNumber: 2,
    startTime: new Date(Date.now() - 2 * 60_000),
    status: 'Active',
    durationMinutes: ''
  };
  const { context, writes, lockCalls, startedAt } = makeContext(record);

  const result = context.refreshActiveSessionDuration_(record.id);

  assert.equal(result.id, record.id);
  assert.equal(result.status, 'Active');
  assert.ok(result.durationMinutes >= 1.9 && result.durationMinutes <= 2.1);
  assert.equal(writes[0].row, 2);
  assert.equal(writes[0].column, 6);
  assert.ok(writes[0].value >= 1.9 && writes[0].value <= 2.1);
  assert.ok(Date.now() - startedAt.getTime() >= 2 * 60_000);
  assert.deepEqual(lockCalls, [['wait', 10000], ['release']]);
}

{
  const record = {
    id: 'session-refresh-paused',
    rowNumber: 3,
    startTime: new Date(Date.now() - 2 * 60_000),
    status: 'Paused',
    durationMinutes: 2
  };
  const { context, writes } = makeContext(record);

  const result = context.refreshActiveSessionDuration_(record.id);

  assert.equal(result.status, 'Paused');
  assert.equal(writes.length, 0);
}

{
  const record = {
    id: 'session-refresh-api',
    rowNumber: 3,
    startTime: new Date(Date.now() - 2 * 60_000),
    status: 'Active',
    durationMinutes: ''
  };
  const { context } = makeContext(record);
  context.assertGoogleIdentity_ = () => {};
  context.jsonResponse_ = body => body;

  const response = context.doPost({
    postData: {
      contents: JSON.stringify({
        action: 'refreshActiveSessionDuration',
        parameters: [record.id],
        idToken: 'test-token'
      })
    }
  });

  assert.equal(response.ok, true);
  assert.equal(response.result.id, record.id);
  assert.equal(response.result.status, 'Active');
}

{
  const record = {
    id: 'session-refresh-current-active',
    rowNumber: 3,
    startTime: new Date(Date.now() - 2 * 60_000),
    status: 'Active',
    durationMinutes: ''
  };
  const { context } = makeContext(record);
  context.assertGoogleIdentity_ = () => {};
  context.jsonResponse_ = body => body;

  const response = context.doPost({
    postData: {
      contents: JSON.stringify({
        action: 'refreshActiveSessionDuration',
        parameters: [],
        idToken: 'test-token'
      })
    }
  });

  assert.equal(response.ok, true);
  assert.equal(response.result.id, record.id);
  assert.match(
    timerStore,
    /action: "refreshActiveSessionDuration",\s*idToken: idToken/
  );
  assert.match(
    timerStore,
    /guard cloudSession\.id == session\.id else[\s\S]*?Another session is running in your Google Sheet/
  );
  assert.match(
    timerStore,
    /"Another session is active in your Google Sheet\."/
  );
  assert.match(
    timerStore,
    /"A session is already running\."/
  );
  assert.match(
    timerStore,
    /"Pause it before starting another\."/
  );
  assert.match(
    timerStore,
    /return "Sync continuing: other completed changes are synced separately/
  );
}

{
  const record = {
    id: 'session-refresh-trigger',
    rowNumber: 4,
    startTime: new Date(Date.now() - 2 * 60_000),
    status: 'Active',
    durationMinutes: ''
  };
  const { context, triggers } = makeContext(record);

  const result = context.installActiveSessionRefreshTrigger();
  assert.match(result, /about every 10 minutes/);
  assert.equal(triggers.length, 1);
  assert.equal(triggers[0].handler, 'refreshActiveSessionDurationForTrigger');
  assert.equal(triggers[0].everyMinutes, 10);

  context.installActiveSessionRefreshTrigger();
  assert.equal(triggers.length, 1);
}

console.log('Active session refresh tests passed.');
