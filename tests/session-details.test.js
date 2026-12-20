const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const script = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');
const context = {};
vm.createContext(context);
vm.runInContext(script, context);
context.getConfiguredCategories_ = () => ['Business', 'Personal'];

assert.equal(
  vm.runInContext('SESSION_HEADERS[19]', context),
  'Details',
  'details are stored after the existing session columns'
);

const withDetails = context.validateSessionInput_({
  activity: 'Plan project',
  details: '  Review the launch checklist  ',
  category: 'Personal'
});
assert.equal(withDetails.details, 'Review the launch checklist');

const withoutDetails = context.validateSessionInput_({
  activity: 'Plan project',
  category: 'Personal'
});
assert.equal(withoutDetails.details, null);

assert.throws(
  () => context.validateSessionInput_({
    activity: 'Plan project',
    details: 'x'.repeat(2001),
    category: 'Personal'
  }),
  /2,000 characters or fewer/
);
assert.throws(
  () => context.validateSessionInput_({
    activity: 'Plan project',
    details: {},
    category: 'Personal'
  }),
  /must be text/
);

console.log('Session details tests passed.');
