const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..');
const storeSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'TimerStore.swift'),
  'utf8'
);
const persistenceSource = fs.readFileSync(
  path.join(root, 'ios', 'Shared', 'TimerSession.swift'),
  'utf8'
);
const clientSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'GoogleAppsScriptClient.swift'),
  'utf8'
);
const viewSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'RecentlyDeletedViews.swift'),
  'utf8'
);
const dashboardSource = fs.readFileSync(
  path.join(root, 'ios', 'App', 'TrackerDashboardViews.swift'),
  'utf8'
);
const syncSource = fs.readFileSync(path.join(root, 'Sync.gs'), 'utf8');
const projectSource = fs.readFileSync(
  path.join(root, 'ios', 'project.yml'),
  'utf8'
);

assert.match(storeSource, /loadRecentlyDeletedSessions/);
assert.match(storeSource, /isLoadingRecentlyDeleted/);
assert.match(storeSource, /restoreRecentlyDeletedSessions/);
assert.match(storeSource, /func restoreRecentlyDeletedSessions\(_ sessionIDs: Set<String>\) async -> Bool/);
assert.match(storeSource, /recentlyRestoredSessionIDs\.formUnion\(sessionIDs\)/);
assert.match(storeSource, /requestedSessionIDs\.formUnion\(recentlyRestoredSessionIDs\)/);
assert.match(storeSource, /func undoRecentlyDeletedRestore\(\) async -> Bool/);
assert.match(storeSource, /PendingRecentlyDeletedRestoreRequest\.sessions/);
assert.match(storeSource, /restoreUndoDeadline = undoDeadline/);
assert.match(storeSource, /startRecentlyDeletedRestoreWorkerIfNeeded/);
assert.match(storeSource, /savePendingRecentlyDeletedRestores/);
assert.match(storeSource, /restoreUndoSessionIDs\.removeAll\(\)/);
assert.match(storeSource, /restoreStatusCount = 0/);
assert.match(storeSource, /synchronizeAfterCurrentSync\(\)/);
const restoreMethodStart = storeSource.indexOf(
  '    func restoreRecentlyDeletedSessions(_ sessionIDs: Set<String>) async -> Bool {'
);
const restoreMethodEnd = storeSource.indexOf(
  'func undoRecentlyDeletedRestore()',
  restoreMethodStart
);
assert.ok(restoreMethodStart >= 0);
assert.ok(restoreMethodEnd > restoreMethodStart);
const restoreMethod = storeSource.slice(restoreMethodStart, restoreMethodEnd);
assert.match(restoreMethod, /restoreUndoDeadline = undoDeadline/);
assert.match(restoreMethod, /sessions = updatedSessions/);
assert.doesNotMatch(restoreMethod, /await mutateRecentlyDeletedSessions/);
const restoreUndoMethodStart = storeSource.indexOf(
  '    func undoRecentlyDeletedRestore() async -> Bool {'
);
const restoreUndoMethodEnd = storeSource.indexOf(
  'func queueRecentlyDeletedSessionDeletion',
  restoreUndoMethodStart
);
assert.ok(restoreUndoMethodStart >= 0);
assert.ok(restoreUndoMethodEnd > restoreUndoMethodStart);
const restoreUndoMethod = storeSource.slice(
  restoreUndoMethodStart,
  restoreUndoMethodEnd
);
assert.match(restoreUndoMethod, /savePendingRecentlyDeletedRestores\(requestsToKeep\)/);
assert.doesNotMatch(restoreUndoMethod, /syncClient\.request/);
assert.match(storeSource, /where !recentlyRestoredSessionIDs\.contains\(sessionID\)/);
assert.match(
  storeSource,
  /pendingRestoredSessions = sessions\.filter[\s\S]*?recentlyRestoredSessionIDs\.contains/
);
assert.match(
  storeSource,
  /!recentlyRestoredSessionIDs\.contains\(session\.id\)/
);
assert.match(storeSource, /func queueRecentlyDeletedSessionDeletion\(_ sessionIDs: Set<String>\) -> Bool/);
assert.match(
  storeSource,
  /let executeAfter = now\.addingTimeInterval\(Self\.deletionUndoDuration\)/
);
assert.match(storeSource, /savePendingRecentlyDeletedDeletions\(updatedRequests\)/);
assert.match(storeSource, /undoableRecentlyDeletedSessionDeletionIDs\.formUnion\(sessionIDs\)/);
assert.match(
  persistenceSource,
  /struct PendingRecentlyDeletedDeletionRequest: Codable, Identifiable, Equatable/
);
assert.match(
  persistenceSource,
  /struct PendingRecentlyDeletedRestoreRequest: Codable, Identifiable, Equatable/
);
assert.match(persistenceSource, /loadPendingRecentlyDeletedDeletions\(\)/);
assert.match(persistenceSource, /loadPendingRecentlyDeletedRestores\(\)/);
assert.match(
  storeSource,
  /let readyRequests = pendingRecentlyDeletedDeletionRequests\.filter \{\s*\$0\.executeAfter <= now\s*\}[\s\S]*?action: "permanentlyDeleteDeletedSessions"[\s\S]*?removeCompletedRecentlyDeletedDeletionRequest\(request\)/
);
assert.match(
  storeSource,
  /private func startSessionDeletionWorkerIfNeeded\(\)[\s\S]*?recentlyDeletedDeletionWorkerTask == nil/
);
assert.match(
  storeSource,
  /private func startRecentlyDeletedDeletionWorkerIfNeeded\(\)[\s\S]*?sessionDeletionWorkerTask == nil/
);
assert.match(
  storeSource,
  /func undoPendingSessionDeletion\(\)[\s\S]*?savePendingDeletionState\([\s\S]*?recentlyDeletedRequests: recentlyDeletedRequestsToKeep/
);
const loadMethodStart = storeSource.indexOf('    func loadRecentlyDeletedSessions() async {');
const loadMethodEnd = storeSource.indexOf('    @discardableResult', loadMethodStart);
assert.notEqual(loadMethodStart, -1);
const loadMethod = storeSource.slice(loadMethodStart, loadMethodEnd);
assert.match(loadMethod, /recentlyDeletedLoadError =/);
assert.match(loadMethod, /await requestRecentlyDeletedPage\(at: 0, replacingLoadedSessions: true\)/);
assert.match(loadMethod, /func loadMoreRecentlyDeletedSessions\(\) async/);
assert.match(loadMethod, /parameters: \[offset\]/);
assert.match(loadMethod, /recentlyDeletedNextOffset = result\.nextOffset/);
assert.doesNotMatch(loadMethod, /while let offset|Task\.yield/);
assert.doesNotMatch(loadMethod, /errorMessage\s*=/);
assert.match(clientSource, /decodeOptionalInteger\(forKey: \.estimatedDurationSeconds\)/);
assert.match(clientSource, /decodeOptionalNumber\(forKey: \.durationMinutes\)/);
assert.ok(clientSource.includes('"\\(action) JSON decoding failed at \\(decodingPath'));
assert.match(clientSource, /case invalidSessionData\(String\)/);
assert.ok(
  storeSource.includes(
    '"sessions[\\(cloud.id)].segments[\\(index)].startTime is not a valid ISO-8601 timestamp.'
  )
);
assert.match(viewSource, /if let loadError = store\.recentlyDeletedLoadError/);
assert.match(viewSource, /Loading deleted sessions/);
assert.match(viewSource, /loadMoreRecentlyDeletedSessions\(\)/);
assert.match(storeSource, /func loadMoreRecentlyDeletedSessions\(\) async/);
assert.match(viewSource, /Chart\(visibleDayCounts\)/);
assert.match(viewSource, /\.zoomableDateChart\(\s*zoom: \$zoom/);
assert.match(viewSource, /ChartZoomResetButton\(zoom: \$zoom\)/);
assert.match(viewSource, /private func openDayDetail\(at date: Date\)/);
assert.match(viewSource, /Chart\(categoryCounts\)/);
assert.match(viewSource, /selectedDayGroup/);
assert.match(viewSource, /Text\("Tap a day to view its deleted sessions\."\)/);
assert.match(viewSource, /private var sessions: \[TrackedSession\]/);
assert.match(viewSource, /Text\("Total tracked time"\)/);
assert.match(viewSource, /navigationTitle\(dayGroup\.title\)/);
assert.doesNotMatch(viewSource, /Text\("Session details"\)/);
assert.doesNotMatch(viewSource, /sessionDetailCard\(session\)/);
assert.match(viewSource, /"Deleted: \\\(formatter\.string\(from: deletedAt\)\) • \\\(timeRange\)"/);
assert.match(viewSource, /formatter\.dateFormat = "EEE, MMM d, yyyy"/);
assert.match(
  viewSource,
  /TrackerSectionHeader\(title: dayGroup\.title\)/
);
assert.match(viewSource, /TrackerCalendar\.formatDuration\(task\.totalDuration\)/);
assert.match(viewSource, /TrackerCalendar\.formatClock\(\$0\)/);
assert.match(storeSource, /recentlyDeletedAtBySessionID/);
assert.match(viewSource, /SwipeToDeleteRow/);
assert.match(viewSource, /continueLabel: "Restore"/);
assert.match(viewSource, /continueSystemImage: "arrow\.uturn\.backward"/);
assert.match(viewSource, /deleteTint: \.red/);
assert.match(viewSource, /SessionSelectionBar/);
assert.match(viewSource, /SessionDeletionUndoBar\(store: store\)/);
assert.match(viewSource, /store\.queueRecentlyDeletedSessionDeletion\(/);
assert.doesNotMatch(viewSource, /isDeleteConfirmationPresented/);
assert.match(
  viewSource,
  /TrackerSectionHeader\(title: "Tasks"\)\s*\.listRowSeparator\(\.hidden\)/
);
assert.doesNotMatch(
  viewSource,
  /header:\s*\{\s*TrackerSectionHeader\(\s*title: "Tasks"/
);
assert.match(
  viewSource,
  /onDelete:\s*\{\s*_ = store\.queueRecentlyDeletedSessionDeletion/
);
assert.doesNotMatch(viewSource, /Restoring \\\(store\.restoreStatusCount\)/);
assert.match(viewSource, /\\\(store\.restoreStatusCount\) restored/);
assert.match(viewSource, /store\.dismissRestoreStatus\(\)/);
assert.match(viewSource, /if store\.isRestoreStatusVisible/);
assert.match(viewSource, /\\\(store\.restoreStatusCount\) restored/);
assert.match(
  storeSource,
  /var isRestoreStatusVisible: Bool \{\s*!isRestoreStatusDismissed &&\s*restoreStatusCount > 0 &&\s*\(restoreUndoDeadline \?\? \.distantPast\) > Date\(\)\s*\}/
);
assert.match(viewSource, /!store\.restoreUndoSessionIDs\.contains\(\$0\.id\)/);
assert.match(viewSource, /!store\.recentlyRestoredSessionIDs\.contains\(\$0\.id\)/);
assert.match(viewSource, /\.transition\(\.move\(edge: \.bottom\)\.combined\(with: \.opacity\)\)/);
assert.match(viewSource, /Button\("Undo"\)/);
assert.match(viewSource, /await store\.undoRecentlyDeletedRestore\(\)/);
assert.match(viewSource, /let didRestore = await store\.restoreRecentlyDeletedSessions/);
assert.match(viewSource, /if didRestore \{\s*dismiss\(\)/);
assert.match(viewSource, /if value\.translation\.height > 40 \{\s*store\.dismissRestoreStatus\(\)/);
assert.doesNotMatch(viewSource, /RestoreStatusBar[\s\S]*ProgressView\(\)/);
const taskDetailSource = viewSource.slice(
  viewSource.indexOf('private struct RecentlyDeletedTaskDetailView')
);
assert.doesNotMatch(taskDetailSource, /title: "Sessions"/);
assert.match(
  taskDetailSource,
  /safeAreaInset\(edge: \.bottom\)[\s\S]*SessionDeletionUndoBar\(store: store\)/
);
assert.doesNotMatch(taskDetailSource, /RestoreStatusBar\(store: store\)/);
assert.match(
  taskDetailSource,
  /queueRecentlyDeletedSessionDeletion\(\s*Set\(task\.sessions\.map\(\\\.id\)\)\s*\)/
);
assert.doesNotMatch(taskDetailSource, /\.alert\("Permanently delete\?"/);
const dayDetailSource = viewSource.slice(
  viewSource.indexOf('private struct RecentlyDeletedDayDetailView')
);
assert.match(dayDetailSource, /SessionDeletionUndoBar\(store: store\)/);
assert.match(dayDetailSource, /pendingRecentlyDeletedSessionDeletionIDs\.contains\(\$0\.id\)/);
assert.match(taskDetailSource, /\.disabled\(store\.isRestoringRecentlyDeleted\)/);
const deleteButtonStart = taskDetailSource.indexOf('Button(role: .destructive)');
const deleteButtonEnd = taskDetailSource.indexOf(
  '.disabled(store.isRestoringRecentlyDeleted)',
  deleteButtonStart
);
assert.ok(deleteButtonStart >= 0);
assert.ok(deleteButtonEnd > deleteButtonStart);
assert.match(
  taskDetailSource.slice(deleteButtonStart, deleteButtonEnd),
  /\.tint\(\.red\)/
);
assert.match(dashboardSource, /continueLabel: String = "Continue"/);
assert.match(dashboardSource, /Label\(continueLabel, systemImage: continueSystemImage\)/);
assert.match(dashboardSource, /deleteTint: Color = \.green/);
assert.match(dashboardSource, /\.tint\(deleteTint\)/);
assert.doesNotMatch(viewSource, /Text\("Delete permanently"\)/);
assert.match(dashboardSource, /Button\("Undo"/);
assert.doesNotMatch(dashboardSource, /deletions queued/i);
assert.doesNotMatch(dashboardSource, /pendingDeletionCount/);
assert.match(storeSource, /var isDeletionStatusVisible: Bool/);
const settingsSource = dashboardSource.slice(
  dashboardSource.indexOf('struct TrackerSettingsView: View')
);
const signOutIndex = settingsSource.indexOf('title: "Sign out"');
const recentlyDeletedIndex = settingsSource.indexOf('Text("Recently Deleted")');
const howSyncIndex = settingsSource.indexOf('Text("How sync works")');
assert.ok(signOutIndex < recentlyDeletedIndex);
assert.ok(recentlyDeletedIndex < howSyncIndex);
const recentlyDeletedCard = settingsSource.slice(
  settingsSource.lastIndexOf('settingsCard {', recentlyDeletedIndex),
  settingsSource.indexOf('settingsCard {', recentlyDeletedIndex + 1)
);
assert.match(recentlyDeletedCard, /Image\(systemName: "trash"\)/);
assert.match(recentlyDeletedCard, /Text\("View and restore deleted sessions\."\)/);
assert.match(
  recentlyDeletedCard,
  /ProgressiveCountLabel\(\s*value: store\.recentlyDeletedTotalCount\s*\)/
);
assert.match(recentlyDeletedCard, /foregroundStyle\(\.red\)/);
assert.match(recentlyDeletedCard, /background\(Color\.red\.opacity\(0\.16\), in: Circle\(\)\)/);
assert.match(syncSource, /case 'getDeletedSessions'/);
assert.match(syncSource, /getDeletedSessions_\(parameters\[0\]\)/);
assert.match(syncSource, /case 'restoreDeletedSessions'/);
assert.match(syncSource, /case 'permanentlyDeleteDeletedSessions'/);
assert.match(projectSource, /App\/RecentlyDeletedViews\.swift/);

console.log('Recently deleted UI and API wiring tests passed.');
