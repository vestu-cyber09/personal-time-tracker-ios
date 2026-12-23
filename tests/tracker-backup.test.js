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
  sourceOwnerEmail = 'owner@example.com',
  mainFolderName = 'Main',
  trackerInMain = true,
  trackerNested = false,
  existingBackupNames = []
} = {}) {
  function makeIterator(items) {
    let index = 0;
    return {
      hasNext: () => index < items.length,
      next: () => items[index++]
    };
  }

  function makeFile(id, name, url) {
    return {
      id,
      name,
      url,
      trashed: false,
      getId() {
        return this.id;
      },
      getName() {
        return this.name;
      },
      getUrl() {
        return this.url;
      },
      setName(value) {
        this.name = value;
      },
      setTrashed(value) {
        this.trashed = value;
      }
    };
  }

  const copies = [];
  const folderFiles = existingBackupNames.map((name, index) =>
    makeFile(`existing-${index}`, name, `https://drive.google.com/file/d/existing-${index}`)
  );
  let sourceFile;
  const nestedFolder = {
    getId: () => 'nested-folder-id',
    getName: () => 'Tracker',
    getFilesByName(name) {
      return makeIterator(
        trackerInMain && name === 'Personal Time Tracker' ? [sourceFile] : []
      );
    },
    getFolders: () => makeIterator([])
  };
  const folder = {
    getId: () => 'main-folder-id',
    getName: () => mainFolderName,
    getFilesByName(name) {
      return makeIterator(
        trackerInMain && !trackerNested && name === 'Personal Time Tracker'
          ? [sourceFile]
          : []
      );
    },
    getFolders: () => makeIterator(trackerNested ? [nestedFolder] : []),
    getFiles: () => makeIterator(folderFiles)
  };
  sourceFile = {
    getId: () => '1bW9O3WJMCha7Wj39Mg_pC4RRi04_RHBFTVRpvXr4jwA',
    getName: () => 'Personal Time Tracker',
    getOwner: () => ({ getEmail: () => sourceOwnerEmail }),
    makeCopy(name, destination) {
      if (failDrive) throw new Error('Drive unavailable');
      assert.equal(destination, folder);
      const duplicateName = folderFiles.some(file =>
        !file.trashed && file.name === name
      ) ? `${name} (1)` : name;
      const copy = makeFile(
        `backup-id-${copies.length}`,
        duplicateName,
        'https://drive.google.com/file/d/backup-id'
      );
      copies.push(copy);
      folderFiles.push(copy);
      return copy;
    }
  };
  const context = {
    Session: {
      getEffectiveUser: () => ({ getEmail: () => 'owner@example.com' })
    },
    LockService: {
      getScriptLock: () => ({
        waitLock: () => {},
        releaseLock: () => {}
      })
    },
    DriveApp: {
      getFoldersByName(name) {
        assert.equal(name, 'Main');
        return makeIterator(folder.getName() === name ? [folder] : []);
      },
      getFileById(id) {
        assert.equal(id, '1bW9O3WJMCha7Wj39Mg_pC4RRi04_RHBFTVRpvXr4jwA');
        return sourceFile;
      },
      getRootFolder: () => ({ getName: () => 'Drive' })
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
  return { context, copies, folderFiles };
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
  assert.equal(response.backup.fileName, 'Personal Time Tracker Backup');
  assert.equal(copies.length, 1);
}

{
  const { context, copies } = createHarness();
  const response = post(context, 'stopSession');

  assert.equal(response.ok, true);
  assert.equal(response.result.status, 'Stopped');
  assert.equal(response.backup.success, true);
  assert.equal(response.backup.fileName, 'Personal Time Tracker Backup');
  assert.equal(copies.length, 1);
}

{
  const { context, copies } = createHarness();
  const response = post(context, 'resumeSession');

  assert.equal(response.ok, true);
  assert.equal(response.result.status, 'Resumed');
  assert.equal(response.backup.success, true);
  assert.equal(response.backup.fileName, 'Personal Time Tracker Backup');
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
  const { context, copies, folderFiles } = createHarness({
    existingBackupNames: [
      'Personal Time Tracker Backup',
      'Personal Time Tracker Backup (1)',
      'Personal Time Tracker Backup - 2026-12-22 12-00-00-000 - pauseSession',
      'Notes'
    ]
  });
  const response = post(context, 'createTrackerBackup');

  assert.equal(response.ok, true);
  assert.equal(response.backup.success, true);
  assert.equal(response.backup.fileName, 'Personal Time Tracker Backup');
  assert.equal(copies.length, 1);
  const remainingBackups = folderFiles.filter(file =>
    !file.trashed &&
    /^Personal Time Tracker Backup(?: \(\d+\)| - .*)?$/.test(file.name)
  );
  assert.equal(remainingBackups.length, 1);
  assert.equal(remainingBackups[0], copies[0]);
  assert.equal(folderFiles.find(file => file.name === 'Notes').trashed, false);
}

{
  const { context, copies } = createHarness({ mainFolderName: 'Other' });
  const response = post(context, 'createTrackerBackup');

  assert.equal(response.ok, true);
  assert.equal(response.backup.success, false);
  assert.match(response.backup.error, /folder named Main/);
  assert.equal(copies.length, 0);
}

{
  const { context, copies } = createHarness({ trackerInMain: false });
  const response = post(context, 'createTrackerBackup');

  assert.equal(response.ok, true);
  assert.equal(response.backup.success, false);
  assert.match(response.backup.error, /Personal Time Tracker not found inside Main/);
  assert.equal(copies.length, 0);
}

{
  const { context, copies } = createHarness({ trackerNested: true });
  const response = post(context, 'createTrackerBackup');

  assert.equal(response.ok, true);
  assert.equal(response.backup.success, true);
  assert.equal(copies.length, 1);
}

{
  const { context, copies, folderFiles } = createHarness({
    failDrive: true,
    existingBackupNames: ['Personal Time Tracker Backup']
  });
  const response = post(context, 'pauseSession');

  assert.equal(response.ok, true);
  assert.equal(response.result.status, 'Paused');
  assert.equal(response.backup.success, false);
  assert.match(response.backup.error, /Drive unavailable/);
  assert.equal(copies.length, 0);
  assert.equal(folderFiles[0].trashed, false);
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
