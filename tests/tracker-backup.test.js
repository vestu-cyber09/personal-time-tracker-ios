const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '..');
const scripts = [
  fs.readFileSync(path.join(root, 'Code.gs'), 'utf8'),
  fs.readFileSync(path.join(root, 'Sync.gs'), 'utf8')
];

function createHarness({
  failDrive = false,
  sourceOwnerEmail = 'owner@example.com'
} = {}) {
  const properties = new Map();
  const copies = [];
  const folder = {
    getId: () => 'backup-folder-id'
  };
  const context = {
    Session: {
      getEffectiveUser: () => ({ getEmail: () => 'owner@example.com' })
    },
    PropertiesService: {
      getScriptProperties() {
        return {
          getProperty: key => properties.get(key) || null,
          setProperty: (key, value) => properties.set(key, value)
        };
      }
    },
    DriveApp: {
      createFolder(name) {
        if (failDrive) throw new Error('Drive unavailable');
        assert.equal(name, 'Personal Time Tracker Backups');
        return folder;
      },
      getFolderById(id) {
        assert.equal(id, 'backup-folder-id');
        return folder;
      },
      getFileById(id) {
        assert.equal(id, '1bW9O3WJMCha7Wj39Mg_pC4RRi04_RHBFTVRpvXr4jwA');
        return {
          getOwner: () => ({ getEmail: () => sourceOwnerEmail }),
          makeCopy(name, destination) {
            if (failDrive) throw new Error('Drive unavailable');
            assert.equal(destination, folder);
            const copy = {
              name,
              url: 'https://drive.google.com/file/d/backup-id'
            };
            copies.push(copy);
            return {
              getName: () => copy.name,
              getUrl: () => copy.url
            };
          }
        };
      },
      getRootFolder: () => ({ getName: () => 'Drive' })
    },
    Utilities: {
      formatDate: () => '2026-12-23 17-00-00-000'
    },
    ContentService: {
      MimeType: { JSON: 'application/json' },
      createTextOutput(text) {
        return {
          text,
          setMimeType() {
            return this;
          }
        };
      }
    },
    console,
    assertGoogleIdentity_: () => {},
    pauseSession_: () => ({ status: 'Paused' }),
    stopSession_: () => ({ status: 'Stopped' }),
    resumeSession_: () => ({ status: 'Resumed' }),
    getTimerAppData_: () => ({ sessions: [] })
  };
  vm.createContext(context);
  scripts.forEach(script => vm.runInContext(script, context));
  context.assertGoogleIdentity_ = () => {};
  context.pauseSession_ = () => ({ status: 'Paused' });
  context.stopSession_ = () => ({ status: 'Stopped' });
  context.resumeSession_ = () => ({ status: 'Resumed' });
  context.getTimerAppData_ = () => ({ sessions: [] });
  context.refreshActiveSessionDuration_ = () => ({ status: 'Active' });
  return { context, copies };
}

function post(context, action) {
  const response = context.doPost({
    postData: {
      contents: JSON.stringify({
        action,
        parameters: [],
        idToken: 'valid-test-token'
      })
    }
  });
  return JSON.parse(response.text);
}

{
  const { context, copies } = createHarness();
  const response = post(context, 'pauseSession');

  assert.equal(response.ok, true);
  assert.equal(response.result.status, 'Paused');
  assert.equal(response.backup.success, true);
  assert.match(response.backup.fileName, /pauseSession/);
  assert.equal(copies.length, 1);
}

{
  const { context, copies } = createHarness();
  const response = post(context, 'stopSession');

  assert.equal(response.ok, true);
  assert.equal(response.result.status, 'Stopped');
  assert.equal(response.backup.success, true);
  assert.match(response.backup.fileName, /stopSession/);
  assert.equal(copies.length, 1);
}

{
  const { context, copies } = createHarness();
  const response = post(context, 'resumeSession');

  assert.equal(response.ok, true);
  assert.equal(response.result.status, 'Resumed');
  assert.equal(response.backup.success, true);
  assert.match(response.backup.fileName, /resumeSession/);
  assert.equal(copies.length, 1);
}

{
  const { context, copies } = createHarness();
  const response = post(context, 'getTimerAppData');

  assert.equal(response.ok, true);
  assert.equal(response.backup, undefined);
  assert.equal(copies.length, 0);
}

{
  const { context, copies } = createHarness();
  const response = post(context, 'refreshActiveSessionDuration');

  assert.equal(response.ok, true);
  assert.equal(response.backup, undefined);
  assert.equal(copies.length, 0);
}

{
  const { context, copies } = createHarness();
  const response = post(context, 'createTrackerBackup');

  assert.equal(response.ok, true);
  assert.equal(response.result.success, true);
  assert.equal(response.backup.success, true);
  assert.equal(copies.length, 1);
}

{
  const { context, copies } = createHarness({ failDrive: true });
  const response = post(context, 'pauseSession');

  assert.equal(response.ok, true);
  assert.equal(response.result.status, 'Paused');
  assert.equal(response.backup.success, false);
  assert.match(response.backup.error, /Drive unavailable/);
  assert.equal(copies.length, 0);
}

{
  const { context, copies } = createHarness({
    sourceOwnerEmail: 'different-owner@example.com'
  });
  const response = post(context, 'createTrackerBackup');

  assert.equal(response.ok, true);
  assert.equal(response.result.success, false);
  assert.match(response.result.error, /account that owns its spreadsheet/);
  assert.equal(copies.length, 0);
}

console.log('Tracker backup tests passed.');
