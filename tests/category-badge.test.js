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
  /Text\(item\)\s*\.font\(\.body\.weight\(\.medium\)\)\s*\.foregroundStyle\(\.primary\)/
);
assert.match(
  categoryMenuSource,
  /Image\(systemName: "checkmark"\)[\s\S]*?\.foregroundStyle\(\.white\)/
);
assert.match(
  categoryMenuSource,
  /if category == item \{[\s\S]*?Image\(systemName: "checkmark"\)[\s\S]*?Text\(item\)[\s\S]*?Spacer\(minLength: 0\)/
);
assert.match(categoryMenuSource, /RoundedRectangle\(cornerRadius: 22, style: \.continuous\)/);
assert.doesNotMatch(categoryMenuSource, /Color\.white\.opacity\(0\.12\)\)\s*\.frame\(height: 0\.5\)/);
const categoryPickerRow = timerSource.slice(
  timerSource.indexOf('private var categoryPickerRow: some View'),
  categoryMenuStart
);
assert.match(
  categoryPickerRow,
  /Text\(category\)\s*\.font\(\.body\.weight\(\.semibold\)\)\s*\.foregroundStyle\(TrackerTheme\.accent\)/
);
assert.match(categoryPickerRow, /chevron\.up\.chevron\.down"[\s\S]*?\.foregroundStyle\(TrackerTheme\.accent\)/);
const modeButtonStart = timerSource.indexOf('private func modeButton(');
const modeButtonEnd = timerSource.indexOf('private var estimateDurationLabel:', modeButtonStart);
const modeButtonSource = timerSource.slice(modeButtonStart, modeButtonEnd);
assert.match(modeButtonSource, /if isSelected \{[\s\S]*?\.fill\(TrackerTheme\.accent\)/);
assert.match(timerSource, /TrackerTheme\.categoryMenuSurface/);
assert.doesNotMatch(timerSource, /\.pickerStyle\(\.menu\)/);

console.log('Category badge styling tests passed.');
