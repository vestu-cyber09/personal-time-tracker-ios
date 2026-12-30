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
  /HStack\(alignment: \.lastTextBaseline, spacing: 8\)\s*\{\s*Text\(activeSession\.activity\)[\s\S]*CategoryOutlineBadge\([\s\S]*category: activeSession\.category,[\s\S]*font: \.system\(size: 12, weight: \.semibold\),[\s\S]*scale: 1/
);
assert.match(
  timerView,
  /TextField\("What are you doing\?", text: \$activity, axis: \.vertical\)[\s\S]*\.lineLimit\(1\.\.\.3\)/
);
assert.match(dashboardViews, /var scale: CGFloat = 0\.8/);
assert.match(dashboardViews, /\.scaleEffect\(scale, anchor: \.leading\)/);

console.log('Session active label tests passed.');
