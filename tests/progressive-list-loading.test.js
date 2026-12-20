const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..');
const progressiveSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'ProgressiveRowAppearance.swift'),
  'utf8'
);
const projectSource = fs.readFileSync(
  path.join(root, 'ios', 'project.yml'),
  'utf8'
);
const appSources = [
  'ios/App/RecentlyDeletedViews.swift',
  'ios/App/TimerView.swift',
  'ios/App/TrackerDashboardViews.swift'
].map(file => fs.readFileSync(path.join(root, file), 'utf8'));

assert.match(progressiveSource, /static func indexed\(_ items: \[Item\]\)/);
assert.match(progressiveSource, /staggerFrames = min\(max\(index, 0\), 24\)/);
assert.match(progressiveSource, /UInt64\(staggerFrames\) \* 16_666_667/);
assert.match(progressiveSource, /withAnimation\(reduceMotion \? nil : \.easeOut\(duration: 0\.24\)\)/);
assert.match(progressiveSource, /accessibilityReduceMotion/);
assert.match(projectSource, /App\/ProgressiveRowAppearance\.swift/);
for (const source of appSources) {
  assert.match(source, /progressiveRowAppearance\(index:/);
}
assert.match(
  appSources[0],
  /ProgressiveRowItem\.indexed\(dayGroup\.tasks\)[\s\S]*?progressiveRowAppearance\(index: taskOffset \+ indexedTask\.index\)/
);

console.log('Progressive app list loading tests passed.');
