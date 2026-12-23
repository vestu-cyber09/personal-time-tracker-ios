const SESSION_SEGMENTS_SHEET_NAME = 'Session Segments';
const SESSION_SEGMENTS_HEADERS = [
  'Session ID',
  'Category',
  'Segment Start',
  'Segment End'
];
const SYNC_CHANGES_SHEET_NAME = 'Sync Changes';
const SYNC_CHANGES_HEADERS = ['Revision', 'Timestamp', 'Session ID', 'Change Type'];
const SYNC_CHANGE_TRIGGERS_INSTALLED_KEY = 'trackerSyncChangeTriggersInstalled';
const ACTIVE_SESSION_ID_KEY = 'trackerActiveSessionId';
const MAX_SYNC_DELTA_EVENTS = 500;
const TIMER_HISTORY_PAGE_SIZE = 25;
const IMPORTED_DURATION_TOLERANCE_MINUTES = 0.001;
const GOOGLE_WEB_CLIENT_ID = '379492729086-ce3g64qqdiaa2e0t95vnn1bbtf3hbuvj.apps.googleusercontent.com';
const GOOGLE_IOS_CLIENT_ID = '379492729086-8ul2oba437nd78vu8uvbrrud3skk552c.apps.googleusercontent.com';

function getSessionData(idToken) {
  assertGoogleIdentity_(idToken);
  return getTimerAppData_();
}

function startSession(payload, idToken) {
  assertGoogleIdentity_(idToken);
  return startSession_(payload);
}

function stopSession(sessionId, requestedEndTime, idToken) {
  assertGoogleIdentity_(idToken);
  return stopSession_(sessionId, requestedEndTime);
}

function pauseSession(sessionId, requestedPauseTime, idToken) {
  assertGoogleIdentity_(idToken);
  return pauseSession_(sessionId, requestedPauseTime);
}

function resumeSession(sessionId, requestedResumeTime, idToken) {
  assertGoogleIdentity_(idToken);
  return resumeSession_(sessionId, requestedResumeTime);
}

function saveSleepRecord(payload, idToken) {
  assertGoogleIdentity_(idToken);
  return saveSleepRecord_(payload);
}

function refreshActiveSessionDurationForTrigger() {
  const session = refreshActiveSessionDuration_();
  if (!session || session.status !== 'Active') {
    return { updated: false };
  }
  return {
    updated: true,
    sessionId: session.id,
    durationMinutes: session.durationMinutes
  };
}

function repairTrackerMetricStorage() {
  const sessionsSheet = getSessionsSheet_();
  const segmentsSheet = getSessionSegmentsSheet_();
  backfillSessionSegments_(sessionsSheet, segmentsSheet);
  const sleepSheet = getSleepSheet_();
  SpreadsheetApp.flush();
  const sessionMetricErrors = metricFormulaErrorCount_(
    sessionsSheet,
    2,
    sessionsSheet.getLastRow() - 1,
    11,
    5
  );
  const sleepMetricErrors = metricFormulaErrorCount_(
    sleepSheet,
    2,
    sleepSheet.getLastRow() - 1,
    4,
    8
  );
  return {
    sessionRows: Math.max(0, sessionsSheet.getLastRow() - 1),
    segmentRows: Math.max(0, segmentsSheet.getLastRow() - 1),
    sleepRows: Math.max(0, sleepSheet.getLastRow() - 1),
    sessionMetricErrors: sessionMetricErrors,
    sleepMetricErrors: sleepMetricErrors
  };
}

function metricFormulaErrorCount_(sheet, firstRow, rowCount, firstColumn, columnCount) {
  if (rowCount <= 0) {
    return 0;
  }
  return sheet.getRange(firstRow, firstColumn, rowCount, columnCount)
    .getValues()
    .reduce(function (total, row) {
      return total + row.filter(function (value) {
        return typeof value === 'string' &&
          /^#(?:REF!|VALUE!|DIV\/0!|N\/A|NAME\?|NUM!|NULL!)/.test(value);
      }).length;
    }, 0);
}

function installActiveSessionRefreshTrigger() {
  const handler = 'refreshActiveSessionDurationForTrigger';
  const existing = ScriptApp.getProjectTriggers().some(function (trigger) {
    return trigger.getHandlerFunction() === handler;
  });
  if (existing) {
    return 'The 10-minute active-session refresh is already installed.';
  }

  ScriptApp.newTrigger(handler).timeBased().everyMinutes(10).create();
  return 'The active session will refresh in Google Sheets about every 10 minutes.';
}

function authorizeTrackerOwnerEmailAccess() {
  if (!Session.getEffectiveUser().getEmail()) {
    throw new Error('The tracker owner account could not be verified.');
  }
  // Use a deliberately invalid token to authorize and check the external request.
  UrlFetchApp.fetch(
    'https://oauth2.googleapis.com/tokeninfo?id_token=setup-probe-invalid',
    { method: 'get', muteHttpExceptions: true }
  );
}

function doPost(event) {
  try {
    if (!event || !event.postData || typeof event.postData.contents !== 'string') {
      throw new Error('A JSON request body is required.');
    }

    const request = JSON.parse(event.postData.contents);
    assertGoogleIdentity_(request.idToken);
    const parameters = Array.isArray(request.parameters) ? request.parameters : [];
    let result;
    let backup = null;
    switch (request.action) {
    case 'getTimerAppData':
    case 'getSessionData':
      result = getTimerAppData_(parameters[0], parameters[1], parameters[2]);
      break;
    case 'getTimerAppBootstrap':
      result = getTimerAppBootstrap_(parameters[0]);
      break;
    case 'getSessionHistoryPage':
      result = getSessionHistoryPage_(parameters[0]);
      break;
    case 'getSleepHistoryPage':
      result = getSleepHistoryPage_(parameters[0]);
      break;
    case 'startSession':
      result = startSession_(parameters[0]);
      break;
    case 'updateSessionEstimate':
      result = updateSessionEstimate_(parameters[0], parameters[1]);
      break;
    case 'updateSessionInterruption':
      result = updateSessionInterruption_(parameters[0], parameters[1]);
      break;
    case 'stopSession':
      result = stopSession_(parameters[0], parameters[1]);
      break;
    case 'deleteCompletedSessions':
      result = deleteCompletedSessions_(parameters[0]);
      break;
    case 'getDeletedSessions':
      result = getDeletedSessions_(parameters[0]);
      break;
    case 'restoreDeletedSessions':
      result = restoreDeletedSessions_(parameters[0]);
      break;
    case 'permanentlyDeleteDeletedSessions':
      result = permanentlyDeleteDeletedSessions_(parameters[0]);
      break;
    case 'deleteCompletedSessionInterval':
      result = deleteCompletedSessionInterval_(
        parameters[0],
        parameters[1],
        parameters[2]
      );
      break;
    case 'pauseSession':
      result = pauseSession_(parameters[0], parameters[1]);
      break;
    case 'resumeSession':
      result = resumeSession_(parameters[0], parameters[1]);
      break;
    case 'refreshActiveSessionDuration':
      if (parameters[0] !== undefined) {
        validateSessionId_(parameters[0]);
      }
      result = refreshActiveSessionDuration_(parameters[0]);
      if (!result) {
        throw new Error('The active session could not be found.');
      }
      break;
    case 'importCompletedSession':
      result = importCompletedSession_(parameters[0]);
      break;
    case 'saveSleepRecord':
      result = saveSleepRecord_(parameters[0]);
      break;
    case 'createTrackerBackup':
      backup = attemptTrackerBackup_('manual');
      result = backup;
      break;
    default:
      throw new Error('The requested sync action is not supported.');
    }
    if (shouldBackupTrackerAfterAction_(request.action)) {
      backup = attemptTrackerBackup_(request.action);
    }
    const response = { ok: true, result: result };
    if (backup) {
      response.backup = backup;
    }
    return jsonResponse_(response);
  } catch (error) {
    const message = error && error.message
      ? error.message
      : 'The sync request could not be completed.';
    return jsonResponse_({ ok: false, error: message });
  }
}

function assertGoogleIdentity_(idToken) {
  if (typeof idToken !== 'string' || idToken.trim() === '') {
    throw new Error('Sign in with Google to sync your sessions.');
  }

  const ownerEmail = String(Session.getEffectiveUser().getEmail() || '').trim().toLowerCase();
  if (!ownerEmail) {
    throw new Error('The tracker owner account could not be verified.');
  }

  const tokenDigest = Utilities.computeDigest(Utilities.DigestAlgorithm.SHA_256, idToken);
  const cacheKey = 'google-id-token-' + Utilities.base64EncodeWebSafe(tokenDigest);
  const cache = CacheService.getScriptCache();
  let claims = null;
  let loadedFromCache = false;
  const cachedClaims = cache.get(cacheKey);
  if (cachedClaims) {
    try {
      claims = JSON.parse(cachedClaims);
      loadedFromCache = true;
    } catch (error) {
      cache.remove(cacheKey);
    }
  }
  if (!claims) {
    let response;
    try {
      response = UrlFetchApp.fetch(
        'https://oauth2.googleapis.com/tokeninfo?id_token=' + encodeURIComponent(idToken),
        {
          method: 'get',
          muteHttpExceptions: true
        }
      );
    } catch (error) {
      throw new Error('Google sign-in verification is temporarily unavailable.');
    }
    if (response.getResponseCode() !== 200) {
      throw new Error('Google sign-in expired or could not be verified. Sign in again.');
    }
    try {
      claims = JSON.parse(response.getContentText());
    } catch (error) {
      throw new Error('Google returned an invalid sign-in response.');
    }
  }

  const allowedClientIds = [GOOGLE_WEB_CLIENT_ID, GOOGLE_IOS_CLIENT_ID];
  const verified = claims.email_verified === true || claims.email_verified === 'true';
  const expiration = Number(claims.exp);
  const validIssuer = claims.iss === 'accounts.google.com' ||
    claims.iss === 'https://accounts.google.com';
  if (allowedClientIds.indexOf(claims.aud) === -1 ||
      String(claims.email || '').trim().toLowerCase() !== ownerEmail ||
      !verified ||
      !validIssuer ||
      !Number.isFinite(expiration) ||
      expiration * 1000 <= Date.now()) {
    throw new Error('Sign in with the Google account that owns this tracker.');
  }
  if (!loadedFromCache) {
    const remainingSeconds = Math.floor(expiration - Date.now() / 1000);
    cache.put(cacheKey, JSON.stringify(claims), Math.max(1, Math.min(300, remainingSeconds)));
  }
}

function jsonResponse_(body) {
  return ContentService.createTextOutput(JSON.stringify(body))
    .setMimeType(ContentService.MimeType.JSON);
}

function installTrackerSyncChangeTriggers() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  getOrCreateSyncChangesSheet_();
  const requiredHandlers = [
    { name: 'handleTrackerSheetEdit_', event: 'onEdit' },
    { name: 'handleTrackerSheetChange_', event: 'onChange' }
  ];
  const existingHandlers = new Set(ScriptApp.getProjectTriggers().map(function (trigger) {
    return trigger.getHandlerFunction();
  }));
  requiredHandlers.forEach(function (handler) {
    if (existingHandlers.has(handler.name)) {
      return;
    }
    const builder = ScriptApp.newTrigger(handler.name).forSpreadsheet(spreadsheet);
    if (handler.event === 'onEdit') {
      builder.onEdit().create();
    } else {
      builder.onChange().create();
    }
  });
  recordSyncFullRefresh_();
  PropertiesService.getScriptProperties()
    .setProperty(SYNC_CHANGE_TRIGGERS_INSTALLED_KEY, '1');
  return 'Incremental session sync is enabled. The next sync will refresh the full session list.';
}

function handleTrackerSheetEdit_(event) {
  if (!event || !event.range || typeof event.range.getSheet !== 'function') {
    return;
  }
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const editedRange = event.range;
    const sheet = editedRange.getSheet();
    const sheetName = sheet.getName();
    if (sheetName === SESSIONS_SHEET_NAME ||
        sheetName === DASHBOARD_SHEET_NAME ||
        sheetName === SYNC_CHANGES_SHEET_NAME) {
      recordSyncFullRefresh_();
      return;
    }
    if (sheetName !== SESSION_SEGMENTS_SHEET_NAME) {
      return;
    }
    const firstColumn = editedRange.getColumn();
    const lastColumn = firstColumn + editedRange.getNumColumns() - 1;
    if (firstColumn <= 1 && lastColumn >= 1) {
      recordSyncFullRefresh_();
      return;
    }
    const sessionIDs = sheet.getRange(
      editedRange.getRow(),
      1,
      editedRange.getNumRows(),
      1
    ).getValues().map(function (row) {
      return String(row[0] || '');
    }).filter(Boolean);
    if (sessionIDs.length === 0) {
      recordSyncFullRefresh_();
      return;
    }
    recordSyncChanges_(Array.from(new Set(sessionIDs)).map(function (sessionID) {
      return { sessionID: sessionID, type: 'upsert' };
    }));
  } finally {
    lock.releaseLock();
  }
}

function handleTrackerSheetChange_(event) {
  if (!event || event.changeType === 'EDIT') {
    return;
  }
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    recordSyncFullRefresh_();
  } finally {
    lock.releaseLock();
  }
}

function getOrCreateSyncChangesSheet_() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  let sheet = spreadsheet.getSheetByName(SYNC_CHANGES_SHEET_NAME);
  if (!sheet) {
    sheet = spreadsheet.insertSheet(SYNC_CHANGES_SHEET_NAME);
    sheet.getRange(1, 1, 1, SYNC_CHANGES_HEADERS.length)
      .setValues([SYNC_CHANGES_HEADERS]);
    sheet.hideSheet();
    return sheet;
  }
  const headers = sheet.getRange(1, 1, 1, SYNC_CHANGES_HEADERS.length).getValues()[0];
  if (!SYNC_CHANGES_HEADERS.every(function (header, index) {
    return headers[index] === header;
  })) {
    throw new Error('The Sync Changes sheet headers do not match the required schema.');
  }
  if (!sheet.isSheetHidden()) {
    sheet.hideSheet();
  }
  return sheet;
}

function getSyncRevision_(sheet) {
  return Math.max(0, sheet.getLastRow() - 1);
}

function recordSyncChanges_(changes) {
  if (!changes || changes.length === 0) {
    return;
  }
  const sheet = getOrCreateSyncChangesSheet_();
  const firstRevision = getSyncRevision_(sheet) + 1;
  const timestamp = new Date();
  const rows = changes.map(function (change, index) {
    return [
      firstRevision + index,
      timestamp,
      change.sessionID,
      change.type
    ];
  });
  sheet.getRange(sheet.getLastRow() + 1, 1, rows.length, SYNC_CHANGES_HEADERS.length)
    .setValues(rows);
  SpreadsheetApp.flush();
}

function recordSyncFullRefresh_() {
  recordSyncChanges_([{ sessionID: '*', type: 'full' }]);
}

function recordSessionSyncChange_(sessionID, status, type) {
  const properties = PropertiesService.getScriptProperties();
  if (status === 'Active') {
    properties.setProperty(ACTIVE_SESSION_ID_KEY, sessionID);
  } else if (status === 'Paused' || status === 'Completed') {
    if (properties.getProperty(ACTIVE_SESSION_ID_KEY) === sessionID) {
      properties.deleteProperty(ACTIVE_SESSION_ID_KEY);
    }
  }
  recordSyncChanges_([{ sessionID: sessionID, type: type || 'upsert' }]);
}

function trackerSyncTriggersInstalled_() {
  if (PropertiesService.getScriptProperties()
    .getProperty(SYNC_CHANGE_TRIGGERS_INSTALLED_KEY) !== '1') {
    return false;
  }
  const handlers = new Set(ScriptApp.getProjectTriggers().map(function (trigger) {
    return trigger.getHandlerFunction();
  }));
  return handlers.has('handleTrackerSheetEdit_') &&
    handlers.has('handleTrackerSheetChange_');
}

function getSyncDelta_(sinceRevision, requestedSessionIDs, includeSleepRecords) {
  const properties = PropertiesService.getScriptProperties();
  if (!trackerSyncTriggersInstalled_() ||
      !Number.isInteger(sinceRevision) ||
      sinceRevision < 0) {
    return null;
  }
  const changesSheet = getOrCreateSyncChangesSheet_();
  const currentRevision = getSyncRevision_(changesSheet);
  if (sinceRevision > currentRevision ||
      currentRevision - sinceRevision > MAX_SYNC_DELTA_EVENTS) {
    return null;
  }
  const changeCount = currentRevision - sinceRevision;
  const changes = changeCount === 0
    ? []
    : changesSheet.getRange(
      sinceRevision + 2,
      1,
      changeCount,
      SYNC_CHANGES_HEADERS.length
    ).getValues();
  const changedSessions = new Map();
  changes.forEach(function (row, index) {
    if (Number(row[0]) !== sinceRevision + index + 1 || row[3] === 'full') {
      changedSessions.clear();
      return;
    }
    changedSessions.set(String(row[2]), String(row[3]));
  });
  if (changes.some(function (row, index) {
    return Number(row[0]) !== sinceRevision + index + 1 || row[3] === 'full';
  })) {
    return null;
  }

  const deletedSessionIDs = [];
  const changedSessionIDs = [];
  for (const [sessionID, type] of changedSessions.entries()) {
    if (type === 'delete') {
      deletedSessionIDs.push(sessionID);
    } else if (type === 'upsert') {
      changedSessionIDs.push(sessionID);
    } else {
      return null;
    }
  }
  const activeSessionID = properties.getProperty(ACTIVE_SESSION_ID_KEY);
  const requestedIDs = Array.isArray(requestedSessionIDs)
    ? requestedSessionIDs.map(String).filter(Boolean)
    : [];
  requestedIDs.forEach(validateSessionId_);
  const idsToRead = Array.from(new Set(
    changedSessionIDs.concat(requestedIDs, activeSessionID || [])
  ));
  const sessionsSheet = getSessionsSheetForDelta_();
  const segmentsSheet = getSessionSegmentsSheetForDelta_();
  if (!sessionsSheet || !segmentsSheet) {
    return null;
  }
  const segments = readSessionSegments_(segmentsSheet, idsToRead);
  const records = readSessionRecords_(sessionsSheet, segments, idsToRead);
  const recordsByID = new Map(records.map(function (record) {
    return [String(record.id), record];
  }));
  if (changedSessionIDs.some(function (sessionID) {
    return !recordsByID.has(sessionID);
  }) || records.some(function (record) {
    return sessionSegmentsFor_(segments, String(record.id)).length === 0;
  })) {
    return null;
  }
  if (activeSessionID &&
      (!recordsByID.has(activeSessionID) ||
       recordsByID.get(activeSessionID).status !== 'Active')) {
    return null;
  }
  const sessions = records.map(function (record) {
    return toSessionObject_(
      record,
      sessionSegmentsFor_(segments, String(record.id))
    );
  });
  const activeSession = activeSessionID
    ? sessions.find(function (session) { return session.id === activeSessionID; }) || null
    : null;
  const categories = getConfiguredCategories_();
  return {
    isFullSnapshot: false,
    sessions: sessions,
    deletedSessionIDs: deletedSessionIDs,
    activeSession: activeSession,
    categories: categories,
    sleepRecords: includeSleepRecords === false ? [] : readSleepRecords_(),
    includesSleepRecords: includeSleepRecords !== false,
    productiveCategories: PRODUCTIVE_CATEGORIES.slice(),
    unproductiveCategories: UNPRODUCTIVE_CATEGORIES.slice(),
    personalCategories: getPersonalCategories_(
      readSessionCategoryValues_(sessionsSheet),
      categories
    ),
    serverTime: new Date().toISOString(),
    syncRevision: currentRevision
  };
}

function getSessionsSheetForDelta_() {
  const sheet = SpreadsheetApp.openById(SPREADSHEET_ID)
    .getSheetByName(SESSIONS_SHEET_NAME);
  if (!sheet || sheet.getLastRow() < 1) {
    return null;
  }
  const headers = sheet.getRange(1, 1, 1, SESSION_HEADERS.length).getValues()[0];
  return SESSION_HEADERS.every(function (header, index) {
    return headers[index] === header;
  }) ? sheet : null;
}

function getSessionSegmentsSheetForDelta_() {
  const sheet = SpreadsheetApp.openById(SPREADSHEET_ID)
    .getSheetByName(SESSION_SEGMENTS_SHEET_NAME);
  if (!sheet || sheet.getLastRow() < 1) {
    return null;
  }
  const headers = sheet.getRange(1, 1, 1, SESSION_SEGMENTS_HEADERS.length).getValues()[0];
  return SESSION_SEGMENTS_HEADERS.every(function (header, index) {
    return headers[index] === header;
  }) ? sheet : null;
}

function readSessionCategoryValues_(sheet) {
  const lastRow = sheet.getLastRow();
  if (lastRow < 2) {
    return [];
  }
  return sheet.getRange(2, 3, lastRow - 1, 1).getValues().map(function (row) {
    return { category: row[0] };
  });
}

function getTimerAppData_(sinceRevision, requestedSessionIDs, includeSleepRecords) {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    const delta = getSyncDelta_(
      sinceRevision,
      requestedSessionIDs,
      includeSleepRecords
    );
    if (delta) {
      return delta;
    }
    const sessionsSheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    backfillSessionSegments_(sessionsSheet, segmentsSheet);
    const segmentRecords = readSessionSegments_(segmentsSheet);
    const sessionRecords = readSessionRecords_(sessionsSheet, segmentRecords);
    const records = sessionRecords.map(function (record) {
      return toSessionObject_(record, sessionSegmentsFor_(segmentRecords, record.id));
    }).sort(function (a, b) {
      return b.startTime.localeCompare(a.startTime);
    });
    const sessions = sessionInterruptionMinutesForSessions_(records);
    const categories = getConfiguredCategories_();
    const activeSessions = sessions.filter(function (session) {
      return session.status === 'Active';
    });

    if (activeSessions.length > 1) {
      throw new Error('The Sessions sheet contains more than one active session.');
    }
    const properties = PropertiesService.getScriptProperties();
    if (activeSessions.length === 1) {
      properties.setProperty(ACTIVE_SESSION_ID_KEY, activeSessions[0].id);
    } else {
      properties.deleteProperty(ACTIVE_SESSION_ID_KEY);
    }
    const syncChangesSheet = getOrCreateSyncChangesSheet_();

    return {
      isFullSnapshot: true,
      sessions: sessions,
      deletedSessionIDs: [],
      activeSession: activeSessions.length === 1 ? activeSessions[0] : null,
      categories: categories,
      sleepRecords: includeSleepRecords === false ? [] : readSleepRecords_(),
      includesSleepRecords: includeSleepRecords !== false,
      productiveCategories: PRODUCTIVE_CATEGORIES.slice(),
      unproductiveCategories: UNPRODUCTIVE_CATEGORIES.slice(),
      personalCategories: getPersonalCategories_(sessionRecords, categories),
      serverTime: new Date().toISOString(),
      syncRevision: getSyncRevision_(syncChangesSheet)
    };
  } finally {
    lock.releaseLock();
  }
}

function getTimerAppBootstrap_(requestedSessionIDs) {
  const snapshot = getTimerAppData_(null, requestedSessionIDs, false);
  const sessions = snapshot.sessions.slice(0, TIMER_HISTORY_PAGE_SIZE);
  const includedIDs = new Set(sessions.map(function (session) {
    return session.id;
  }));
  const requestedIDs = Array.isArray(requestedSessionIDs)
    ? new Set(requestedSessionIDs.map(String))
    : new Set();
  snapshot.sessions.forEach(function (session) {
    if (requestedIDs.has(session.id) && !includedIDs.has(session.id)) {
      sessions.push(session);
      includedIDs.add(session.id);
    }
  });
  const sleepRecords = readSleepRecords_().sort(function (a, b) {
    return String(b.wakeUpDate).localeCompare(String(a.wakeUpDate)) ||
      String(b.wakeUpTime).localeCompare(String(a.wakeUpTime));
  });
  const sleepPage = sleepRecords.slice(0, TIMER_HISTORY_PAGE_SIZE);
  const deletedPage = getDeletedSessions_(0);

  return Object.assign({}, snapshot, {
    isFullSnapshot: false,
    sessions: sessions,
    sleepRecords: sleepPage,
    includesSleepRecords: true,
    nextSleepOffset: Math.min(TIMER_HISTORY_PAGE_SIZE, sleepRecords.length) <
      sleepRecords.length
      ? TIMER_HISTORY_PAGE_SIZE
      : null,
    recentlyDeletedSessions: deletedPage.sessions,
    recentlyDeletedNextOffset: deletedPage.nextOffset,
    recentlyDeletedTotalCount: deletedPage.totalCount,
    sessionHistoryTotalCount: snapshot.sessions.length,
    nextSessionOffset: Math.min(TIMER_HISTORY_PAGE_SIZE, snapshot.sessions.length) <
      snapshot.sessions.length
      ? TIMER_HISTORY_PAGE_SIZE
      : null
  });
}

function getSessionHistoryPage_(requestedOffset) {
  const offset = Number(requestedOffset);
  if (!Number.isSafeInteger(offset) || offset < 0) {
    throw new Error('The session history page offset is invalid.');
  }
  const snapshot = getTimerAppData_(null, [], false);
  const sessions = snapshot.sessions.slice(offset, offset + TIMER_HISTORY_PAGE_SIZE);
  const nextOffset = offset + sessions.length < snapshot.sessions.length
    ? offset + sessions.length
    : null;
  return {
    sessions: sessions,
    nextOffset: nextOffset,
    serverTime: new Date().toISOString()
  };
}

function getSleepHistoryPage_(requestedOffset) {
  const offset = Number(requestedOffset);
  if (!Number.isSafeInteger(offset) || offset < 0) {
    throw new Error('The sleep history page offset is invalid.');
  }
  const records = readSleepRecords_().sort(function (a, b) {
    return String(b.wakeUpDate).localeCompare(String(a.wakeUpDate)) ||
      String(b.wakeUpTime).localeCompare(String(a.wakeUpTime));
  });
  const sleepRecords = records.slice(offset, offset + TIMER_HISTORY_PAGE_SIZE);
  const nextOffset = offset + sleepRecords.length < records.length
    ? offset + sleepRecords.length
    : null;
  return {
    sleepRecords: sleepRecords,
    nextOffset: nextOffset,
    serverTime: new Date().toISOString()
  };
}

function pauseSession_(sessionId, requestedPauseTime) {
  validateSessionId_(sessionId);
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    const sessionsSheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    backfillSessionSegments_(sessionsSheet, segmentsSheet);
    const segmentRecords = readSessionSegments_(segmentsSheet);
    const records = readSessionRecords_(sessionsSheet, segmentRecords);
    const record = records.find(function (item) { return item.id === sessionId; });

    if (!record) {
      throw new Error('The requested session was not found.');
    }
    if (record.status === 'Paused') {
      return toSessionObject_(record, sessionSegmentsFor_(segmentRecords, sessionId));
    }
    if (record.status !== 'Active') {
      throw new Error('The requested session is not active.');
    }

    const pauseTime = requestedPauseTime === undefined
      ? new Date()
      : parseClientTimestamp_(requestedPauseTime, 'pause time');
    validateClientTimestampNotInFuture_(pauseTime, 'pause time');
    closeOpenSessionSegment_(segmentsSheet, sessionId, pauseTime);
    const segments = sessionSegmentsFor_(readSessionSegments_(segmentsSheet), sessionId);
    const elapsedMilliseconds = sessionElapsedMilliseconds_(segments, pauseTime);
    sessionsSheet.getRange(record.rowNumber, 6).setValue(elapsedMilliseconds / 60000);
    sessionsSheet.getRange(record.rowNumber, 6).setNumberFormat('0.00');
    SpreadsheetApp.flush();
    recordSessionSyncChange_(sessionId, 'Paused');

    return toSessionObject_(Object.assign({}, record, {
      durationMinutes: elapsedMilliseconds / 60000,
      status: 'Paused'
    }), segments);
  } finally {
    lock.releaseLock();
  }
}

function resumeSession_(sessionId, requestedResumeTime) {
  validateSessionId_(sessionId);
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    const sessionsSheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    backfillSessionSegments_(sessionsSheet, segmentsSheet);
    const segmentRecords = readSessionSegments_(segmentsSheet);
    const records = readSessionRecords_(sessionsSheet, segmentRecords);
    const record = records.find(function (item) {
      return item.id === sessionId;
    });

    if (!record) {
      throw new Error('The requested session was not found.');
    }
    if (record.status === 'Active') {
      return toSessionObject_(record, sessionSegmentsFor_(segmentRecords, sessionId));
    }
    if (record.status !== 'Paused') {
      throw new Error('The requested session is not paused.');
    }
    if (records.some(function (item) { return item.status === 'Active'; })) {
      throw new Error('Pause or stop the running activity before resuming this session.');
    }

    const resumeTime = requestedResumeTime === undefined
      ? new Date()
      : parseClientTimestamp_(requestedResumeTime, 'resume time');
    validateClientTimestampNotInFuture_(resumeTime, 'resume time');
    const previousSegments = sessionSegmentsFor_(segmentRecords, sessionId);
    const previousEndTime = previousSegments.length > 0
      ? previousSegments[previousSegments.length - 1].endTime
      : null;
    if (previousEndTime && resumeTime.getTime() < previousEndTime.getTime()) {
      throw new Error('The resume time cannot be before the previous pause.');
    }
    segmentsSheet.appendRow([sessionId, record.category, resumeTime, '']);
    const segmentRow = segmentsSheet.getLastRow();
    segmentsSheet.getRange(segmentRow, 3).setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
    sessionsSheet.getRange(record.rowNumber, 5, 1, 3).setValues([['', '', record.date]]);
    SpreadsheetApp.flush();
    recordSessionSyncChange_(sessionId, 'Active');

    const resumedRecord = Object.assign({}, record, {
      endTime: '',
      durationMinutes: '',
      status: 'Active'
    });
    return toSessionObject_(
      resumedRecord,
      sessionSegmentsFor_(readSessionSegments_(segmentsSheet), sessionId)
    );
  } finally {
    lock.releaseLock();
  }
}

function importCompletedSession_(payload) {
  if (!payload || typeof payload !== 'object') {
    throw new Error('Session details are required.');
  }
  const sessionId = validateSessionId_(payload.sessionId);
  const taskId = payload.taskId === undefined
    ? sessionId
    : validateSessionId_(payload.taskId);
  const sessionEstimateChangeCount = payload.sessionEstimateChangeCount === undefined
    ? 0
    : validateEstimateChangeCount_(payload.sessionEstimateChangeCount);
  const sessionInput = validateSessionInput_(payload);
  const initialEstimatedDurationSeconds = initialEstimateSecondsForPayload_(
    payload,
    sessionInput.estimatedDurationSeconds
  );
  const startTime = parseClientTimestamp_(payload.startTime, 'start time');
  const endTime = parseClientTimestamp_(payload.endTime, 'end time');
  validateClientTimestampNotInFuture_(startTime, 'start time');
  validateClientTimestampNotInFuture_(endTime, 'end time');
  const wallDurationMilliseconds = endTime.getTime() - startTime.getTime();
  if (wallDurationMilliseconds <= 0) {
    throw new Error('The session end time must be after its start time.');
  }
  const interruptionOverrideSeconds = payload.interruptionOverrideSeconds === undefined ||
      payload.interruptionOverrideSeconds === null ||
      payload.interruptionOverrideSeconds === ''
    ? null
    : Number(payload.interruptionOverrideSeconds);
  if (interruptionOverrideSeconds !== null &&
      (!Number.isInteger(interruptionOverrideSeconds) ||
       interruptionOverrideSeconds < 0 ||
       interruptionOverrideSeconds > Math.floor(wallDurationMilliseconds / 1000))) {
    throw new Error('The interruption override cannot exceed the session total duration.');
  }

  const requestedDurationMinutes = payload.durationMinutes === undefined
    ? wallDurationMilliseconds / 60000
    : Number(payload.durationMinutes);
  const durationMinutes = normalizeImportedSessionDuration_(
    requestedDurationMinutes,
    wallDurationMilliseconds
  );
  const requestedSegmentsDurationMinutes = payload.segmentsDurationMinutes === undefined
    ? durationMinutes
    : Number(payload.segmentsDurationMinutes);
  const segmentsDurationMinutes = normalizeImportedSessionDuration_(
    requestedSegmentsDurationMinutes,
    wallDurationMilliseconds
  );
  const importedSegments = validateImportedSegments_(
    payload.segments,
    startTime,
    endTime,
    segmentsDurationMinutes
  );

  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    const sessionsSheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    backfillSessionSegments_(sessionsSheet, segmentsSheet);
    const segmentRecords = readSessionSegments_(segmentsSheet);
    const records = readSessionRecords_(sessionsSheet, segmentRecords);
    const existing = records.find(function (record) { return record.id === sessionId; });
    if (existing) {
      if (existing.activity !== sessionInput.activity ||
          (existing.details || '') !== (sessionInput.details || '') ||
          existing.category !== sessionInput.category ||
          (existing.timerMode || 'stopwatch') !== sessionInput.timerMode ||
          estimatedSecondsForRecord_(existing) !== sessionInput.estimatedDurationSeconds ||
          existing.taskId !== taskId) {
        throw new Error('This request ID is already associated with a different session.');
      }
      if (existing.status !== 'Completed') {
        throw new Error('This session already exists as an active or paused cloud session.');
      }
      if (sessionInterruptionOverrideSeconds_(existing) !== interruptionOverrideSeconds) {
        throw new Error('This request ID is already associated with a different interruption.');
      }
      syncCompletedSleepRecord_(existing);
      return toSessionObject_(existing, sessionSegmentsFor_(readSessionSegments_(segmentsSheet), sessionId));
    }

    const sessionDate = sessionDateFor_(sessionInput.category, startTime, endTime);
    const taskEstimateChangeCount = records.reduce(function (total, record) {
      return String(record.taskId) === taskId
        ? total + normalizeEstimateChangeCount_(record.sessionEstimateChangeCount)
        : total;
    }, sessionEstimateChangeCount);
    let storedDurationMinutes = durationMinutes;
    if (interruptionOverrideSeconds !== null) {
      const importedSegmentMinutes = importedSegments.reduce(function (total, segment) {
        return total + Math.max(
          0,
          segment.endTime.getTime() - segment.startTime.getTime()
        ) / 60000;
      }, 0);
      const baselineSession = {
        id: sessionId,
        startTime: startTime.toISOString(),
        endTime: endTime.toISOString(),
        status: 'Completed',
        durationMinutes: importedSegmentMinutes,
        interruptionMinutes: Math.max(
          0,
          wallDurationMilliseconds / 60000 - importedSegmentMinutes
        ),
        interruptionOverrideSeconds: null,
        segments: importedSegments.map(function (segment) {
          return {
            startTime: segment.startTime.toISOString(),
            endTime: segment.endTime.toISOString()
          };
        })
      };
      const otherSessions = records.map(function (record) {
        return toSessionObject_(
          record,
          sessionSegmentsFor_(segmentRecords, record.id)
        );
      });
      otherSessions.push(baselineSession);
      const netInterruptionMinutes = sessionInterruptionMinutes_(
        baselineSession,
        otherSessions
      );
      const otherActivityMinutes = Math.max(
        0,
        wallDurationMilliseconds / 60000 -
          importedSegmentMinutes -
          netInterruptionMinutes
      );
      const boundedOtherActivityMinutes = Math.min(
        otherActivityMinutes,
        Math.max(
          0,
          wallDurationMilliseconds / 60000 - interruptionOverrideSeconds / 60
        )
      );
      storedDurationMinutes = Math.max(
        0,
        wallDurationMilliseconds / 60000 -
          interruptionOverrideSeconds / 60 -
          boundedOtherActivityMinutes
      );
    }
    sessionsSheet.appendRow([
      sessionId,
      sessionInput.activity,
      sessionInput.category,
      startTime,
      endTime,
      storedDurationMinutes,
      spreadsheetDateValue_(sessionDate),
      sessionInput.estimatedDurationMinutes === null ? '' : sessionInput.estimatedDurationMinutes,
      sessionInput.timerMode,
      sessionInput.estimatedDurationSeconds === null ? '' : sessionInput.estimatedDurationSeconds,
      '',
      '',
      '',
      '',
      '',
      taskId,
      sessionEstimateChangeCount,
      taskEstimateChangeCount,
      initialEstimatedDurationSeconds === null ? '' : initialEstimatedDurationSeconds,
      sessionInput.details === null ? '' : sessionInput.details,
      interruptionOverrideSeconds === null ? '' : interruptionOverrideSeconds
    ]);
    const row = sessionsSheet.getLastRow();
    sessionsSheet.getRange(row, 4, 1, 2).setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
    sessionsSheet.getRange(row, 6).setNumberFormat('0.00');
    sessionsSheet.getRange(row, 7).setNumberFormat('yyyy-mm-dd');
    sessionsSheet.getRange(row, 17, 1, 2).setNumberFormat('0');
    writeSessionCalculatedFormulas_(sessionsSheet, row, 1);

    const firstSegmentRow = segmentsSheet.getLastRow() + 1;
    segmentsSheet.getRange(firstSegmentRow, 1, importedSegments.length, 4).setValues(
      importedSegments.map(function (segment) {
        return [sessionId, sessionInput.category, segment.startTime, segment.endTime];
      })
    );
    segmentsSheet.getRange(firstSegmentRow, 3, importedSegments.length, 2)
      .setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
    SpreadsheetApp.flush();
    recordSessionSyncChange_(sessionId, 'Completed');

    const imported = {
      rowNumber: row,
      id: sessionId,
      taskId: taskId,
      activity: sessionInput.activity,
      details: sessionInput.details,
      category: sessionInput.category,
      startTime: startTime,
      endTime: endTime,
      durationMinutes: durationMinutes,
      interruptionOverrideSeconds: interruptionOverrideSeconds,
      estimatedDurationMinutes: sessionInput.estimatedDurationMinutes,
      estimatedDurationSeconds: sessionInput.estimatedDurationSeconds,
      initialEstimatedDurationSeconds: initialEstimatedDurationSeconds,
      sessionEstimateChangeCount: sessionEstimateChangeCount,
      taskEstimateChangeCount: taskEstimateChangeCount,
      timerMode: sessionInput.timerMode,
      date: sessionDate,
      status: 'Completed'
    };
    syncCompletedSleepRecord_(imported);
    return toSessionObject_(imported, importedSegments);
  } finally {
    lock.releaseLock();
  }
}

function normalizeImportedSessionDuration_(durationMinutes, wallDurationMilliseconds) {
  const wallDurationMinutes = wallDurationMilliseconds / 60000;
  if (!Number.isFinite(durationMinutes) ||
      durationMinutes < 0 ||
      durationMinutes > wallDurationMinutes + IMPORTED_DURATION_TOLERANCE_MINUTES) {
    throw new Error('The session duration is invalid.');
  }
  return Math.min(durationMinutes, wallDurationMinutes);
}

function validateImportedSegments_(segments, startTime, endTime, durationMinutes) {
  if (segments === undefined || segments === null) {
    return [{
      startTime: startTime,
      endTime: new Date(startTime.getTime() + durationMinutes * 60000)
    }];
  }
  if (!Array.isArray(segments) || segments.length > 1000) {
    throw new Error('The imported session segments are invalid.');
  }
  if (segments.length === 0) {
    return [{
      startTime: startTime,
      endTime: new Date(startTime.getTime() + durationMinutes * 60000)
    }];
  }

  let previousEnd = null;
  let totalMilliseconds = 0;
  const validatedSegments = segments.map(function (segment) {
    if (!segment || typeof segment !== 'object') {
      throw new Error('The imported session contains an invalid segment.');
    }
    const segmentStart = parseClientTimestamp_(segment.startTime, 'segment start time');
    const segmentEnd = parseClientTimestamp_(segment.endTime, 'segment end time');
    if (segmentStart.getTime() < startTime.getTime() ||
        segmentEnd.getTime() > endTime.getTime() ||
        segmentEnd.getTime() < segmentStart.getTime() ||
        (previousEnd && segmentStart.getTime() < previousEnd.getTime())) {
      throw new Error('The imported session segments overlap or fall outside the session.');
    }
    previousEnd = segmentEnd;
    totalMilliseconds += segmentEnd.getTime() - segmentStart.getTime();
    return {
      startTime: segmentStart,
      endTime: segmentEnd
    };
  });

  if (Math.abs(totalMilliseconds / 60000 - durationMinutes) >
      IMPORTED_DURATION_TOLERANCE_MINUTES) {
    throw new Error('The imported session duration does not match its saved segments.');
  }
  return validatedSegments;
}

function refreshActiveSessionDuration_(sessionId) {
  if (sessionId !== undefined) {
    validateSessionId_(sessionId);
  }
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    const sessionsSheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_(true);
    backfillSessionSegments_(sessionsSheet, segmentsSheet);
    const segmentRecords = readSessionSegments_(segmentsSheet);
    const records = readSessionRecords_(sessionsSheet, segmentRecords);
    const activeRecords = records.filter(function (record) {
      return record.status === 'Active';
    });
    if (activeRecords.length > 1) {
      throw new Error('The Sessions sheet contains more than one active session.');
    }

    const record = sessionId === undefined
      ? activeRecords[0]
      : records.find(function (item) { return item.id === sessionId; });
    if (!record) {
      if (sessionId !== undefined) {
        throw new Error('The requested session was not found.');
      }
      return null;
    }

    const segments = sessionSegmentsFor_(segmentRecords, record.id);
    if (record.status !== 'Active') {
      return toSessionObject_(record, segments);
    }

    const durationMinutes = sessionElapsedMilliseconds_(segments, new Date()) / 60000;
    sessionsSheet.getRange(record.rowNumber, 6)
      .setValue(durationMinutes)
      .setNumberFormat('0.00');
    SpreadsheetApp.flush();
    return toSessionObject_(Object.assign({}, record, {
      durationMinutes: durationMinutes
    }), segments);
  } finally {
    lock.releaseLock();
  }
}

function getSessionSegmentsSheet_(skipNormalization) {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  let sheet = spreadsheet.getSheetByName(SESSION_SEGMENTS_SHEET_NAME);
  if (!sheet) {
    sheet = spreadsheet.insertSheet(SESSION_SEGMENTS_SHEET_NAME);
    sheet.getRange(1, 1, 1, SESSION_SEGMENTS_HEADERS.length)
      .setValues([SESSION_SEGMENTS_HEADERS]);
    sheet.hideSheet();
    return sheet;
  }

  const headers = sheet.getRange(1, 1, 1, SESSION_SEGMENTS_HEADERS.length).getValues()[0];
  if (!SESSION_SEGMENTS_HEADERS.every(function (header, index) {
    return headers[index] === header;
  })) {
    throw new Error('The Session Segments sheet headers do not match the required schema.');
  }
  const lastRow = sheet.getLastRow();
  if (lastRow > 1) {
    normalizeDateColumn_(sheet, 3, lastRow, 'segment start time', false);
    normalizeDateColumn_(sheet, 4, lastRow, 'segment end time', false);
  }
  if (!skipNormalization && !sheet.isSheetHidden()) {
    sheet.hideSheet();
  }
  if (!skipNormalization && lastRow > 1) {
    setNumberFormatOnce_(
      sheet,
      sheet.getRange(2, 3, lastRow - 1, 2),
      'yyyy-mm-dd h:mm:ss AM/PM',
      'session-segment-date-time'
    );
  }
  return sheet;
}

function backfillSessionSegments_(sessionsSheet, segmentsSheet) {
  const segments = readSessionSegments_(segmentsSheet);
  const sessions = readSessionRecords_(sessionsSheet, segments);
  const existingSessionIds = new Set(segments.map(function (segment) {
    return segment.sessionId;
  }));
  const missing = sessions.filter(function (session) {
    return !existingSessionIds.has(session.id);
  }).map(function (session) {
    const startTimeLabel = 'start time for session ' + session.id +
      (session.rowNumber ? ' in row ' + session.rowNumber : '');
    const startTime = toValidDate_(
      session.startTime,
      startTimeLabel
    );
    const segmentEnd = session.status === 'Completed'
      ? toValidDate_(session.endTime, 'end time for session ' + session.id)
      : session.status === 'Paused'
        ? new Date(startTime.getTime() + Number(session.durationMinutes) * 60000)
        : '';
    return [session.id, session.category, startTime, segmentEnd];
  });

  if (missing.length === 0) {
    return;
  }
  const firstRow = segmentsSheet.getLastRow() + 1;
  segmentsSheet.getRange(firstRow, 1, missing.length, SESSION_SEGMENTS_HEADERS.length)
    .setValues(missing);
  segmentsSheet.getRange(firstRow, 3, missing.length, 2)
    .setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  SpreadsheetApp.flush();
}

function readSessionSegments_(sheet, requestedSessionIDs) {
  const segmentsSheet = sheet || getSessionSegmentsSheet_();
  const lastRow = segmentsSheet.getLastRow();
  if (lastRow < 2) {
    return [];
  }
  let rows;
  if (Array.isArray(requestedSessionIDs)) {
    const idRange = segmentsSheet.getRange(2, 1, lastRow - 1, 1);
    rows = requestedSessionIDs.reduce(function (matches, sessionId) {
      idRange.createTextFinder(String(sessionId))
        .matchEntireCell(true)
        .findAll()
        .forEach(function (match) {
          const rowNumber = match.getRow();
          matches.push({
            rowNumber: rowNumber,
            values: segmentsSheet.getRange(
              rowNumber,
              1,
              1,
              SESSION_SEGMENTS_HEADERS.length
            ).getValues()[0]
          });
        });
      return matches;
    }, []);
  } else {
    rows = segmentsSheet.getRange(2, 1, lastRow - 1, SESSION_SEGMENTS_HEADERS.length)
      .getValues()
      .map(function (values, index) {
        return { values: values, rowNumber: index + 2 };
      });
  }
  return rows
    .filter(function (row) {
      return row.values[0] !== '' && row.values[0] !== null;
    })
    .map(function (row) {
      const values = row.values;
      return {
        rowNumber: row.rowNumber,
        sessionId: String(values[0]),
        category: String(values[1]),
        startTime: toValidDate_(values[2], 'segment start time'),
        endTime: values[3] === '' || values[3] === null
          ? null
          : toValidDate_(values[3], 'segment end time')
      };
    })
    .sort(function (a, b) {
      return a.startTime.getTime() - b.startTime.getTime();
    });
}

function sessionSegmentsFor_(segments, sessionId) {
  const seen = new Set();
  return segments.filter(function (segment) {
    if (segment.sessionId !== sessionId) {
      return false;
    }
    const signature = JSON.stringify([
      segment.sessionId,
      segment.category,
      segment.startTime.getTime(),
      segment.endTime ? segment.endTime.getTime() : null
    ]);
    if (seen.has(signature)) {
      return false;
    }
    seen.add(signature);
    return true;
  });
}

function sessionElapsedMilliseconds_(segments, atTime) {
  return segments.reduce(function (total, segment) {
    const endTime = segment.endTime || atTime;
    const duration = endTime.getTime() - segment.startTime.getTime();
    if (segment.endTime && duration < 0) {
      throw new Error('A session segment ends before it starts.');
    }
    return total + Math.max(0, duration);
  }, 0);
}

function closeOpenSessionSegment_(segmentsSheet, sessionId, endTime) {
  const openSegment = readSessionSegments_(segmentsSheet).filter(function (segment) {
    return segment.sessionId === sessionId && segment.endTime === null;
  }).pop();
  if (!openSegment) {
    throw new Error('The active session has no open tracking segment.');
  }
  if (endTime.getTime() < openSegment.startTime.getTime()) {
    throw new Error('The segment end time cannot be before its start time.');
  }
  segmentsSheet.getRange(openSegment.rowNumber, 4).setValue(endTime);
  segmentsSheet.getRange(openSegment.rowNumber, 4)
    .setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
}

function validateClientTimestampNotInFuture_(timestamp, label) {
  if (timestamp.getTime() > Date.now() + 5 * 60 * 1000) {
    throw new Error('The ' + label + ' cannot be more than five minutes in the future.');
  }
}
