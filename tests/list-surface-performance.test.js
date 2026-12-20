const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const appSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'PersonalTimeTrackerApp.swift'),
  'utf8'
);
const resolverSource = appSource.slice(
  appSource.indexOf('struct ListSurfaceResolver: UIViewRepresentable')
);

assert.match(resolverSource, /private weak var styledWindow: UIWindow\?/);
assert.match(resolverSource, /func applyListSurfaceIfNeeded\(\)/);
assert.match(
  resolverSource,
  /guard let window, window !== styledWindow else \{ return \}/
);
assert.doesNotMatch(resolverSource, /override func layoutSubviews\(\)/);

console.log('List surface styling is guarded against repeated layout scans.');
