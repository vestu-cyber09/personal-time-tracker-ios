const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'PersonalTimeTrackerApp.swift'),
  'utf8'
);

assert.match(source, /import UIKit/);
assert.match(source, /UITableView\.appearance\(\)\.backgroundColor = \.black/);
assert.match(source, /UITableViewCell\.appearance\(\)\.backgroundColor = \.black/);
assert.match(source, /UITableViewHeaderFooterView\.appearance\(\)\.backgroundColor = \.black/);
assert.match(source, /UICollectionView\.appearance\(\)\.backgroundColor = \.black/);
assert.match(
  source,
  /UICollectionView\.appearance\(\s*whenContainedInInstancesOf: \[UIDatePicker\.self\]\s*\)\.backgroundColor = \.clear/
);
assert.match(
  source,
  /UICollectionViewCell\.appearance\(\s*whenContainedInInstancesOf: \[UIDatePicker\.self\]\s*\)\.backgroundColor = \.clear/
);
assert.doesNotMatch(source, /UICollectionViewCell\.appearance\(\)\.backgroundColor = \.black/);
assert.doesNotMatch(
  source,
  /UICollectionViewCell\.appearance\(\s*whenContainedInInstancesOf: \[UICollectionView\.self\]/
);
assert.match(
  source,
  /if #available\(iOS 16\.0, \*\) \{\s*UICalendarView\.appearance\(\)\.backgroundColor = \.clear/
);
assert.match(
  source,
  /UICollectionReusableView\.appearance\(\s*whenContainedInInstancesOf: \[UICollectionView\.self\]\s*\)\.backgroundColor = \.black/
);
assert.match(
  source,
  /UICollectionReusableView\.appearance\(\s*whenContainedInInstancesOf: \[UIDatePicker\.self, UICollectionView\.self\]\s*\)\.backgroundColor = \.clear/
);
assert.match(
  source,
  /UICollectionViewListCell\.appearance\(\s*whenContainedInInstancesOf: \[UICollectionView\.self\]\s*\)\.backgroundColor = \.black/
);
assert.match(
  source,
  /UICollectionViewListCell\.appearance\(\s*whenContainedInInstancesOf: \[UIDatePicker\.self, UICollectionView\.self\]\s*\)\.backgroundColor = \.clear/
);
assert.match(
  source,
  /UIVisualEffectView\.appearance\(\s*whenContainedInInstancesOf: \[UIDatePicker\.self, UICollectionView\.self\]\s*\)\.backgroundColor = \.clear/
);
assert.match(source, /struct ListSurfaceResolver: UIViewRepresentable/);
assert.match(
  source,
  /private func applyListSurface\(\s*to view: UIView,\s*insideCollection: Bool,\s*insideDatePicker: Bool\s*\)/
);
assert.match(source, /view is UIDatePicker \|\| view is UICalendarView/);
assert.match(
  source,
  /let surfaceColor: UIColor = isInsideDatePicker\s*\? \.clear\s*:\s*\.black/
);
assert.match(source, /tableCell\.backgroundConfiguration = \.clear\(\)/);
assert.match(source, /collectionCell\.backgroundConfiguration = \.clear\(\)/);
assert.match(source, /if !isInsideDatePicker \{\s*visualEffectView\.effect = nil/);
assert.match(source, /view\.subviews\.forEach/);

const timerSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
assert.match(timerSource, /\.background\(PersonalTimeTrackerApp\.ListSurfaceResolver\(\)\)/);

const themeSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'Shared', 'TrackerTheme.swift'),
  'utf8'
);
assert.match(themeSource, /static let surface = Color\.black/);
assert.match(themeSource, /static let cardSurface = surface/);

const dashboardSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
assert.doesNotMatch(dashboardSource, /SystemGroupedBackground/);

console.log('List surface appearance tests passed.');
