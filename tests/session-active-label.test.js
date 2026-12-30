const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('path');

const timerView = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
const dashboardViews = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);

assert.match(
  timerView,
  /Text\(activeSession\.activity\)\s*\.font\(\.system\(size: 20\.4, weight: \.semibold\)\)\s*\.foregroundStyle\(\.primary\)\s*\.lineLimit\(3\)\s*\.fixedSize\(horizontal: false, vertical: true\)\s*\.textSelection\(\.enabled\)/
);
assert.match(
  timerView,
  /HStack\(alignment: \.lastTextBaseline, spacing: 8\)\s*\{\s*Text\(activeSession\.activity\)[\s\S]*ActiveSessionCategoryBadge\(category: activeSession\.category\)/
);
assert.match(
  timerView,
  /private struct ActiveSessionCategoryBadge: View[\s\S]*@ScaledMetric\(relativeTo: \.headline\) private var fontSize: CGFloat = 17[\s\S]*private let scale: CGFloat = 0\.64[\s\S]*\.font\(\.system\(size: fontSize \* scale, weight: \.semibold\)\)[\s\S]*\.padding\(\.horizontal, 7 \* scale\)[\s\S]*\.stroke\(color, lineWidth: scale\)/
);
assert.match(
  timerView,
  /TextField\("What are you doing\?", text: \$activity, axis: \.vertical\)[\s\S]*\.font\(\.body\)[\s\S]*\.textFieldStyle\(\.plain\)[\s\S]*\.lineLimit\(1\.\.\.5\)[\s\S]*\.frame\(maxWidth: \.infinity, alignment: \.leading\)/
);
assert.match(
  timerView,
  /TextField\("Add details", text: \$details, axis: \.vertical\)[\s\S]*\.font\(\.body\)[\s\S]*\.textFieldStyle\(\.plain\)[\s\S]*\.lineLimit\(2\.\.\.5\)[\s\S]*\.frame\(maxWidth: \.infinity, alignment: \.leading\)/
);
assert.match(dashboardViews, /var scale: CGFloat = 0\.8/);
assert.match(dashboardViews, /\.scaleEffect\(scale, anchor: \.leading\)/);

console.log('Session active label tests passed.');
