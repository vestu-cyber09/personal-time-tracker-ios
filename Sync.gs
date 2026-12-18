const SESSION_SEGMENTS_SHEET_NAME = 'Session Segments';
const SESSION_SEGMENTS_HEADERS = [
  'Session ID',
  'Category',
  'Segment Start',
  'Segment End'
];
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
    switch (request.action) {
    case 'getTimerAppData':
    case 'getSessionData':
      result = getTimerAppData_();
      break;
    case 'startSession':
      result = startSession_(parameters[0]);
      break;
    case 'updateSessionEstimate':
      result = updateSessionEstimate_(parameters[0], parameters[1]);
      break;
    case 'stopSession':
      result = stopSession_(parameters[0], parameters[1]);
      break;
    case 'deleteCompletedSessions':
      result = deleteCompletedSessions_(parameters[0]);
      break;
    case 'getDeletedSessions':
      result = getDeletedSessions_();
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
      validateSessionId_(parameters[0]);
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
    default:
      throw new Error('The requested sync action is not supported.');
    }
    return jsonResponse_({ ok: true, result: result });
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

function getTimerAppData_() {
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    removeSpreadsheetCharts_();
    const sessionsSheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    backfillSessionSegments_(sessionsSheet, segmentsSheet);
    const segmentRecords = readSessionSegments_(segmentsSheet);
    const sessions = readSessionRecords_(sessionsSheet, segmentRecords).map(function (record) {
      return toSessionObject_(record, sessionSegmentsFor_(segmentRecords, record.id));
    }).sort(function (a, b) {
      return b.startTime.localeCompare(a.startTime);
    }).map(function (session, index, allSessions) {
      return Object.assign({}, session, {
        interruptionMinutes: sessionInterruptionMinutes_(session, allSessions)
      });
    });
    const dashboard = SpreadsheetApp.openById(SPREADSHEET_ID)
      .getSheetByName(DASHBOARD_SHEET_NAME);
    if (!dashboard) {
      throw new Error('The Dashboard sheet was not found.');
    }
    ensureDashboardAnalyticsLayout_(dashboard);
    initializeDashboardSessionViews_(dashboard);
    const activeSessions = sessions.filter(function (session) {
      return session.status === 'Active';
    });

    if (activeSessions.length > 1) {
      throw new Error('The Sessions sheet contains more than one active session.');
    }

    return {
      sessions: sessions,
      activeSession: activeSessions.length === 1 ? activeSessions[0] : null,
      categories: getConfiguredCategories_(),
      sleepRecords: readSleepRecords_(),
      productiveCategories: PRODUCTIVE_CATEGORIES.slice(),
      unproductiveCategories: UNPRODUCTIVE_CATEGORIES.slice(),
      personalCategories: getPersonalCategories_(),
      serverTime: new Date().toISOString()
    };
  } finally {
    lock.releaseLock();
  }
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

  const requestedDurationMinutes = payload.durationMinutes === undefined
    ? wallDurationMilliseconds / 60000
    : Number(payload.durationMinutes);
  const durationMinutes = normalizeImportedSessionDuration_(
    requestedDurationMinutes,
    wallDurationMilliseconds
  );
  const importedSegments = validateImportedSegments_(
    payload.segments,
    startTime,
    endTime,
    durationMinutes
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
          existing.category !== sessionInput.category ||
          (existing.timerMode || 'stopwatch') !== sessionInput.timerMode ||
          estimatedSecondsForRecord_(existing) !== sessionInput.estimatedDurationSeconds ||
          existing.taskId !== taskId) {
        throw new Error('This request ID is already associated with a different session.');
      }
      if (existing.status !== 'Completed') {
        throw new Error('This session already exists as an active or paused cloud session.');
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
    sessionsSheet.appendRow([
      sessionId,
      sessionInput.activity,
      sessionInput.category,
      startTime,
      endTime,
      durationMinutes,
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
      initialEstimatedDurationSeconds === null ? '' : initialEstimatedDurationSeconds
    ]);
    const row = sessionsSheet.getLastRow();
    sessionsSheet.getRange(row, 4, 1, 2).setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
    sessionsSheet.getRange(row, 6).setNumberFormat('0.00');
    sessionsSheet.getRange(row, 7).setNumberFormat('yyyy-mm-dd');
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

    const imported = {
      rowNumber: row,
      id: sessionId,
      taskId: taskId,
      activity: sessionInput.activity,
      category: sessionInput.category,
      startTime: startTime,
      endTime: endTime,
      durationMinutes: durationMinutes,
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
    sheet.getRange(2, 3, lastRow - 1, 2)
      .setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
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

function readSessionSegments_(sheet) {
  const segmentsSheet = sheet || getSessionSegmentsSheet_();
  const lastRow = segmentsSheet.getLastRow();
  if (lastRow < 2) {
    return [];
  }
  return segmentsSheet.getRange(2, 1, lastRow - 1, SESSION_SEGMENTS_HEADERS.length)
    .getValues()
    .map(function (values, index) {
      return { values: values, rowNumber: index + 2 };
    })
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
