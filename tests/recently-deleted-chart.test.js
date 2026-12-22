const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'RecentlyDeletedViews.swift'),
  'utf8'
);

assert.match(
  source,
  /\.navigationDestination\(isPresented: \$isDeletedChartPresented\)[\s\S]*RecentlyDeletedChartDetailView/
);
assert.match(source, /Text\("View detailed chart"\)/);
assert.match(
  source,
  /private struct RecentlyDeletedChartDetailView: View/
);
const mainViewStart = source.indexOf('struct RecentlyDeletedView: View');
const detailViewStart = source.indexOf('private struct RecentlyDeletedChartDetailView');
const mainView = source.slice(mainViewStart, detailViewStart);
assert.doesNotMatch(
  mainView,
  /VStack\(alignment: \.leading, spacing: 8\)[\s\S]*Chart\(dayCounts\)/
);
assert.match(mainView, /\.listRowBackground\(TrackerTheme\.surface\)/);

console.log('Recently Deleted chart tests passed.');
