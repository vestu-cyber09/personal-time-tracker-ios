const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const dashboardSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const tintedDatePickers = dashboardSource.match(
  /DatePicker\("(?:From|To)"[^\n]*\n\s*\.tint\(TrackerTheme\.accent\)/g
) || [];

assert.equal(tintedDatePickers.length, 6);

console.log('Custom date picker accent tests passed.');
