const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'PersonalTimeTrackerApp.swift'),
  'utf8'
);

assert.match(source, /configureNavigationTitleAppearance\(\)/);
assert.match(
  source,
  /UIFontMetrics\(forTextStyle: \.largeTitle\)\.scaledFont\(\s*for: UIFont\.systemFont\(ofSize: 40\.8, weight: \.bold\)\s*\)/
);
assert.match(
  source,
  /UINavigationBar\.appearance\(\)\.largeTitleTextAttributes = \[\.font: largeTitleFont\]/
);

console.log('Large navigation title sizing tests passed.');
