const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const script = fs.readFileSync(path.join(__dirname, '..', 'Sync.gs'), 'utf8');

function createHarness(ownerEmail, fetch) {
  const requests = [];
  const context = {
    Session: {
      getEffectiveUser() {
        return { getEmail: () => ownerEmail };
      }
    },
    UrlFetchApp: {
      fetch(url, options) {
        requests.push({ url, options });
        return fetch();
      }
    }
  };
  vm.createContext(context);
  vm.runInContext(script, context);
  return { context, requests };
}

{
  const { context, requests } = createHarness('owner@example.com', () => ({}));

  context.authorizeTrackerOwnerEmailAccess();

  assert.deepEqual(JSON.parse(JSON.stringify(requests)), [{
    url: 'https://oauth2.googleapis.com/tokeninfo?id_token=setup-probe-invalid',
    options: { method: 'get', muteHttpExceptions: true }
  }]);
}

{
  const { context, requests } = createHarness('', () => ({}));

  assert.throws(
    () => context.authorizeTrackerOwnerEmailAccess(),
    /tracker owner account could not be verified/
  );
  assert.equal(requests.length, 0);
}

{
  const { context } = createHarness('owner@example.com', () => {
    throw new Error('external request is not authorized');
  });

  assert.throws(
    () => context.authorizeTrackerOwnerEmailAccess(),
    /external request is not authorized/
  );
}

console.log('Google sync authorization tests passed.');
