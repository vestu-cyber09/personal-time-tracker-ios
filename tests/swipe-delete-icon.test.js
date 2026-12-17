const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const deleteAction = source.slice(
  source.indexOf('private var deletableRow'),
  source.indexOf('private var rowContent')
);

assert.match(deleteAction, /Image\(systemName: "trash"\)/);
assert.match(deleteAction, /\.font\(\.system\(size: 20, weight: \.semibold\)\)/);
assert.match(deleteAction, /\.frame\(width: 48, height: 48\)/);
assert.match(deleteAction, /\.accessibilityLabel\("Delete"\)/);
assert.match(deleteAction, /\.listRowBackground\(Color\.clear\)/);
assert.doesNotMatch(deleteAction, /^\s+Label\("Delete",/m);

const rowContent = source.slice(
  source.indexOf('private var rowContent'),
  source.indexOf('\nextension View')
);

assert.match(rowContent, /RoundedRectangle\(cornerRadius: 16, style: \.continuous\)/);

console.log('Swipe delete appearance tests passed.');
