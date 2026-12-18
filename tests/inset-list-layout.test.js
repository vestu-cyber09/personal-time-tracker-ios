const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.equal((source.match(/\.listStyle\(\.insetGrouped\)/g) || []).length, 2);
assert.doesNotMatch(source, /\.listStyle\(\.plain\)/);

const dashboardSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
assert.match(
  dashboardSource,
  /struct TrackerDashboardView: View \{[\s\S]*?NavigationStack \{\s*List \{[\s\S]*?\.scrollContentBackground\(\.hidden\)[\s\S]*?\.listStyle\(\.insetGrouped\)/
);

console.log('Inset list layout tests passed.');
