const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'RecentlyDeletedViews.swift'),
  'utf8'
);

assert.match(source, /@State private var isDeletedChartPresented = false/);
assert.match(source, /Button \{\s*isDeletedChartPresented = true[\s\S]*Image\(systemName: "chevron\.right"\)/);
assert.doesNotMatch(source, /NavigationLink \{[\s\S]*RecentlyDeletedChartDetailView/);
assert.match(source, /\.navigationDestination\(isPresented: \$isDeletedChartPresented\)/);

console.log('Recently Deleted chart arrow tests passed.');
