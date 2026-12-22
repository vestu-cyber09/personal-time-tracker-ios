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
  /Text\(activeSession\.activity\)\s*\.font\(\.system\(size: 20\.4, weight: \.semibold\)\)\s*\.foregroundStyle\(\.primary\)/
);
assert.match(
  timerView,
  /CategoryOutlineBadge\([\s\S]*category: activeSession\.category,[\s\S]*font: \.headline,[\s\S]*scale: 0\.64/
);
assert.match(dashboardViews, /var scale: CGFloat = 0\.8/);
assert.match(dashboardViews, /\.scaleEffect\(scale, anchor: \.leading\)/);

console.log('Session active label tests passed.');
