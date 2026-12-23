const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.join(__dirname, '..');
const context = {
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
  console
};

vm.createContext(context);
[
  fs.readFileSync(path.join(root, 'Code.gs'), 'utf8'),
  fs.readFileSync(path.join(root, 'Sync.gs'), 'utf8')
].forEach(script => vm.runInContext(script, context));

context.assertGoogleIdentity_ = () => {};
context.pauseSession_ = () => ({ status: 'Paused' });

function post(action) {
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
  const response = post('pauseSession');

  assert.equal(response.ok, true);
  assert.deepEqual(response.result, { status: 'Paused' });
  assert.equal(Object.prototype.hasOwnProperty.call(response, 'backup'), false);
}

{
  const response = post('createTrackerBackup');

  assert.equal(response.ok, false);
  assert.match(response.error, /not supported/);
}

console.log('Drive backup removal tests passed.');
