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
assert.match(source, /UICollectionView\.appearance\(\)\.backgroundColor = \.black/);
assert.match(source, /UICollectionViewCell\.appearance\(\)\.backgroundColor = \.black/);
assert.match(
  source,
  /UICollectionReusableView\.appearance\(\s*whenContainedInInstancesOf: \[UICollectionView\.self\]\s*\)\.backgroundColor = \.black/
);
assert.match(
  source,
  /UICollectionViewListCell\.appearance\(\s*whenContainedInInstancesOf: \[UICollectionView\.self\]\s*\)\.backgroundColor = \.black/
);
assert.match(source, /struct ListSurfaceResolver: UIViewRepresentable/);
assert.match(source, /private func applyListSurface\(to view: UIView, insideCollection: Bool\)/);
assert.match(source, /visualEffectView\.effect = nil/);
assert.match(source, /view\.subviews\.forEach/);

const timerSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
assert.match(timerSource, /\.background\(PersonalTimeTrackerApp\.ListSurfaceResolver\(\)\)/);

console.log('List surface appearance tests passed.');
