const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
const storeSource = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);

assert.match(source, /prepareSessionContinuation\(request\.session\)/);
assert.match(source, /onChange\(of: store\.pendingSessionContinuationRequest\?\.id\)/);
assert.match(source, /shouldScrollToSessionTop = true[\s\S]*selectedTab = \.session/);
assert.match(source, /Task\.sleep\(nanoseconds: 350_000_000\)/);
assert.match(source, /continuationTitleRevealProgress = 0/);
const titleRevealStart = source.indexOf('activity = request.session.activity');
const titleRevealEnd = source.indexOf(
  'continuationTitleRevealProgress = 1',
  titleRevealStart
);
const detailsRevealStart = source.indexOf(
  'let sessionDetails = request.session.details?',
  titleRevealEnd
);
const detailsRevealEnd = source.indexOf('isDetailsEditorPresented = true', detailsRevealStart);
assert.ok(titleRevealStart >= 0 && titleRevealEnd > titleRevealStart);
assert.ok(detailsRevealStart > titleRevealEnd && detailsRevealEnd > detailsRevealStart);
assert.match(
  source.slice(detailsRevealStart, detailsRevealEnd),
  /guard let sessionDetails, !sessionDetails\.isEmpty else \{[\s\S]*isDetailsEditorPresented = false[\s\S]*return/
);
assert.match(source, /details = sessionDetails\s*isDetailsEditorPresented = true/);
assert.match(source, /continuationDetailsRevealProgress = 1/);
assert.match(
  source,
  /private func prepareSessionContinuation\(_ session: TrackedSession\) \{\s*dismissSessionInputKeyboard\(\)/
);
assert.doesNotMatch(source, /continuationGhostLabel|continuationSourceGeometryID|matchedGeometryEffect/);
const recentSessionsStart = source.indexOf(
  'TrackerSectionHeader(title: "Recent sessions")'
);
const recentSessionsEnd = source.indexOf('.listStyle(.insetGrouped)', recentSessionsStart);
assert.notEqual(recentSessionsStart, -1);
assert.notEqual(recentSessionsEnd, -1);
assert.doesNotMatch(
  source.slice(recentSessionsStart, recentSessionsEnd),
  /matchedGeometryEffect/
);
assert.match(source, /scrollProxy\.scrollTo\("timer-page-top", anchor: \.top\)/);
assert.match(source, /timerMode = session\.timerMode/);
assert.match(source, /continuationTaskID = session\.taskIdentifier/);
assert.match(source, /estimatedDurationSeconds[\s\S]*isEstimateSelectionConfirmed = false/);
assert.match(source, /guard isEstimateSelectionConfirmed,[\s\S]*timerMode == \.timer \|\| includesEstimate/);
assert.match(source, /estimatedDurationSeconds: configuredEstimateSeconds,[\s\S]*taskID: continuationTaskID/);
assert.match(source, /store\.continueCompletedSession\(\s*session,\s*sourceGeometryID:/);
assert.match(storeSource, /pendingSessionContinuationRequest = SessionContinuationRequest\(\s*session: session,\s*sourceGeometryID:/);
assert.doesNotMatch(
  storeSource.slice(
    storeSource.indexOf('func continueCompletedSession'),
    storeSource.indexOf('func takeSessionContinuationRequest')
  ),
  /\bstart\(/
);

console.log('Continue-session setup tests passed.');
