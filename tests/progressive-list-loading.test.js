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
assert.match(
  progressiveSource,
  /func progressiveRowAppearance\(\s*index: Int,\s*file: String = #fileID,\s*line: Int = #line/
);
assert.match(progressiveSource, /Task\.sleep/);
assert.match(progressiveSource, /withAnimation/);
assert.match(progressiveSource, /appearedRows = Set<ProgressiveRowAppearanceKey>/);
assert.match(progressiveSource, /func reset\(\)/);
assert.match(progressiveSource, /session\?\.hasAppeared\(file: file, line: line, index: index\)/);
assert.match(progressiveSource, /revealedVisit == visit/);
assert.match(progressiveSource, /key: appearanceKey/);
assert.match(progressiveSource, /struct HistoryPageLoadingFooter/);
assert.match(projectSource, /App\/ProgressiveRowAppearance\.swift/);
for (const source of appSources) {
  assert.match(source, /progressiveRowAppearance\(index:/);
}
assert.match(
  appSources[0],
  /ProgressiveRowItem\.indexed\(dayGroup\.tasks\)[\s\S]*?progressiveRowAppearance\(index: taskOffset \+ indexedTask\.index\)/
);
assert.match(
  appSources[0],
  /HistoryPageLoadingFooter\([\s\S]*?loadMore: \{ await store\.loadMoreRecentlyDeletedSessions\(\) \}/
);
assert.match(
  appSources[1],
  /getTimerAppBootstrap|loadMoreSessionHistory/
);
assert.match(
  appSources[1],
  /private struct ProgressiveAppearanceCycle[\s\S]*mutating func beginVisit\(\)[\s\S]*session\.reset\(\)[\s\S]*visit \+= 1/
);
assert.match(
  appSources[1],
  /case \.session:\s*sessionAppearance\.beginVisit\(\)[\s\S]*case \.time:\s*timeAppearance\.beginVisit\(\)[\s\S]*case \.sleep:\s*sleepAppearance\.beginVisit\(\)[\s\S]*case \.settings:\s*settingsAppearance\.beginVisit\(\)/
);
assert.match(appSources[1], /progressiveRowAppearanceEnabled, selectedTab == \.session/);
assert.match(appSources[1], /progressiveRowAppearanceEnabled, selectedTab == \.time/);
assert.match(appSources[1], /progressiveRowAppearanceEnabled, selectedTab == \.sleep/);
assert.match(appSources[1], /progressiveRowAppearanceEnabled, selectedTab == \.settings/);
assert.match(appSources[1], /progressiveRowAppearanceVisit, sessionAppearance\.visit/);
assert.match(appSources[1], /progressiveRowAppearanceVisit, timeAppearance\.visit/);
assert.match(appSources[1], /progressiveRowAppearanceVisit, sleepAppearance\.visit/);
assert.match(appSources[1], /progressiveRowAppearanceVisit, settingsAppearance\.visit/);
assert.match(
  appSources[2],
  /loadMoreSleepHistory|loadMoreSessionHistory/
);

console.log('Progressive app list loading tests passed.');
