const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const appRoot = path.join(__dirname, '..', 'ios', 'App');
const dashboardSource = fs.readFileSync(
  path.join(appRoot, 'TrackerDashboardViews.swift'),
  'utf8'
);
const timerSource = fs.readFileSync(
  path.join(appRoot, 'TimerView.swift'),
  'utf8'
);

assert.match(dashboardSource, /struct CategoryOutlineBadge: View/);
assert.match(dashboardSource, /TrackerPalette\.categoryColor\(category\)/);
assert.match(dashboardSource, /\.stroke\(color, lineWidth: 1\)/);
assert.match(dashboardSource, /let font: Font/);
assert.match(dashboardSource, /\.font\(font\)/);
assert.match(dashboardSource, /\.padding\(\.vertical, 0\)/);
assert.match(dashboardSource, /\.fixedSize\(\)\s*\.scaleEffect\(0\.8, anchor: \.leading\)/);
assert.match(dashboardSource, /font: \.subheadline\.weight\(\.semibold\)/);
assert.match(timerSource, /font: \.headline/);
assert.match(timerSource, /private var categoryPickerRow: some View/);
assert.match(timerSource, /private var categoryOptionsMenu: some View/);
assert.match(timerSource, /private let categoryMenuRowHeight: CGFloat = 48/);
assert.match(timerSource, /let menuWidth = min\(250, max\(0, containerSize\.width - 32\)\)/);
const categoryMenuStart = timerSource.indexOf('private var categoryOptionsMenu: some View');
const categoryMenuEnd = timerSource.indexOf('private var recentSessions:', categoryMenuStart);
const categoryMenuSource = timerSource.slice(categoryMenuStart, categoryMenuEnd);
assert.match(categoryMenuSource, /\.frame\(height: categoryMenuRowHeight, alignment: \.leading\)/);
assert.match(categoryMenuSource, /\.fixedSize\(horizontal: false, vertical: true\)/);
assert.match(
  categoryMenuSource,
  /Text\(item\)\s*\.foregroundStyle\(\.primary\)/
);
assert.match(categoryMenuSource, /Image\(systemName: "checkmark"\)[\s\S]*?\.foregroundStyle\(\.primary\)/);
assert.doesNotMatch(categoryMenuSource, /TrackerTheme\.accent/);
assert.match(
  categoryMenuSource,
  /Text\(item\)[\s\S]*?Spacer\(minLength: 0\)[\s\S]*?Image\(systemName: "checkmark"\)/
);
const categoryPickerRow = timerSource.slice(
  timerSource.indexOf('private var categoryPickerRow: some View'),
  categoryMenuStart
);
assert.match(categoryPickerRow, /Text\(category\)\s*\.foregroundStyle\(\.primary\)/);
assert.doesNotMatch(categoryPickerRow, /Text\(category\)[\s\S]*?TrackerTheme\.accent/);
const modeButtonStart = timerSource.indexOf('private func modeButton(');
const modeButtonEnd = timerSource.indexOf('private var estimateDurationLabel:', modeButtonStart);
const modeButtonSource = timerSource.slice(modeButtonStart, modeButtonEnd);
assert.match(modeButtonSource, /if isSelected \{[\s\S]*?\.fill\(TrackerTheme\.accent\)/);
assert.match(timerSource, /TrackerTheme\.categoryMenuSurface/);
assert.match(
  timerSource,
  /\.fill\(Color\.white\.opacity\(0\.12\)\)\s*\.frame\(height: 0\.5\)/
);
assert.doesNotMatch(timerSource, /\.pickerStyle\(\.menu\)/);

console.log('Category badge styling tests passed.');
