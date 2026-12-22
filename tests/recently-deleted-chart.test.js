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
assert.match(
  source,
  /zoomableDateChart\([\s\S]*?onTap: openDayDetail\(at:\)/
);
assert.match(
  source,
  /private func openDayDetail\(at date: Date\)[\s\S]*?selectedDayGroup = dayGroup[\s\S]*?isDayDetailPresented = true/
);
assert.match(
  source,
  /Button \{\s*openDayDetail\(for: item\)[\s\S]*?Image\(systemName: "chevron\.right"\)/
);
assert.match(source, /private struct RecentlyDeletedDayDetailView: View/);
assert.match(source, /Chart\(categoryCounts\)/);
assert.match(
  source,
  /\.navigationDestination\(isPresented: \$isDayDetailPresented\)[\s\S]*RecentlyDeletedDayDetailView/
);
assert.doesNotMatch(source, /Deletions by category/);
const mainViewStart = source.indexOf('struct RecentlyDeletedView: View');
const detailViewStart = source.indexOf('private struct RecentlyDeletedChartDetailView');
const mainView = source.slice(mainViewStart, detailViewStart);
assert.doesNotMatch(
  mainView,
  /VStack\(alignment: \.leading, spacing: 8\)[\s\S]*Chart\(dayCounts\)/
);
assert.match(
  mainView,
  /title: dayGroup\.title,\s*backgroundColor: TrackerTheme\.surface/
);
assert.match(
  mainView,
  /\.navigationDestination\(isPresented: \$isDeletedDayDetailPresented\)[\s\S]*RecentlyDeletedDayDetailView/
);
assert.match(
  mainView,
  /\.navigationDestination\(isPresented: \$isDeletedTaskDetailPresented\)[\s\S]*RecentlyDeletedTaskDetailView/
);

console.log('Recently Deleted chart tests passed.');
