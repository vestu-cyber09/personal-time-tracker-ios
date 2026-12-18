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

console.log('List surface appearance tests passed.');
