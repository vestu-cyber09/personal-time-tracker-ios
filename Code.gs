const SPREADSHEET_ID = '1bW9O3WJMCha7Wj39Mg_pC4RRi04_RHBFTVRpvXr4jwA';
const SESSIONS_SHEET_NAME = 'Sessions';
const TIME_ZONE = 'Asia/Kolkata';
const DASHBOARD_SHEET_NAME = 'Dashboard';
const SLEEP_SHEET_NAME = 'Sleep Log';
const TASK_SUMMARY_SHEET_NAME = 'Task Summary';
const DELETED_BACKUP_SHEET_NAME = 'Deleted Backup';
const DELETED_BACKUP_HEADERS = [
  'Backed Up At',
  'Expires At',
  'Source',
  'Session ID',
  'Original Row JSON'
];
const CATEGORY_START_ROW = 12;
const CATEGORY_CAPACITY = 32;
const SLEEP_HEADERS = [
  'Wake-up Date',
  'Sleep Start',
  'Wake-up Time',
  'Total Sleep in Minutes',
  'Sleep Quality (1-5)',
  'Sleep Session ID',
  'First Productive Activity',
  'Morning Routine Elapsed in Minutes',
  'Morning Routine Activities in Minutes',
  'Morning Entertainment in Minutes',
  'Productive Time on Wake-up Date in Minutes'
];
const TASK_SUMMARY_HEADERS = [
  'Task ID',
  'Total Estimated Work (Minutes)',
  'Actual Work (Minutes)',
  'Interruption (Minutes)',
  'Total Duration (Minutes)',
  'Over/Under Estimate (Minutes)'
];
const SESSION_HEADERS = [
  'Session ID',
  'Activity',
  'Category',
  'Start Time',
  'End Time',
  'Duration in Minutes',
  'Date',
  'Estimated Duration in Minutes',
  'Timer Mode',
  'Estimated Duration in Seconds',
  'Total Elapsed Minutes',
  'Tracked Time from Segments (Minutes)',
  'Other Activities During Pauses (Minutes)',
  'Interruption Minutes',
  'Over/Under Estimate (Minutes)',
  'Task ID',
  'Estimate Changes in Session',
  'Estimate Changes for Task',
  'Initial Estimated Duration in Seconds',
  'Details',
  'Interruption Override in Seconds',
  'Status'
];
const SESSION_CATEGORIES = ['Business', 'Studies', 'Entertainment', 'Personal', 'Sleep', 'Family'];

function dashboardCategoryColor_(category) {
  switch (String(category).trim().toLowerCase()) {
    case 'business':
      return '#22C55E';
    case 'studies':
      return '#F28C28';
    case 'entertainment':
      return '#E53935';
    case 'personal':
      return '#9400D3';
    case 'family':
      return '#2563EB';
    case 'sleep':
      return '#D000A8';
    case 'morning routine':
      return '#E6C229';
    default:
      return '#8b949e';
  }
}
const PRODUCTIVE_CATEGORIES = ['Business', 'Studies'];
const UNPRODUCTIVE_CATEGORIES = ['Entertainment'];

function installCategoryEditTrigger_() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  const matchingTriggers = ScriptApp.getProjectTriggers().filter(function (trigger) {
    const handler = trigger.getHandlerFunction();
    return handler === 'handleDashboardCategoryEdit' ||
      handler === 'handleDashboardCategoryEdit_';
  });

  matchingTriggers.forEach(function (trigger) {
    ScriptApp.deleteTrigger(trigger);
  });
  ScriptApp.newTrigger('handleDashboardCategoryEdit_')
    .forSpreadsheet(spreadsheet)
    .onEdit()
    .create();

  return 'Category changes in the Dashboard will now update the tracker.';
}

function setupSleepTracking_() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  spreadsheet.setSpreadsheetTimeZone(TIME_ZONE);
  const dashboard = spreadsheet.getSheetByName(DASHBOARD_SHEET_NAME);
  if (!dashboard) {
    throw new Error('The Dashboard sheet is missing. Run createDashboardSheet_ from the Apps Script editor.');
  }

  const existingCategories = readDashboardCategories_(dashboard);
  const categories = existingCategories.filter(function (category) {
    return category.toLowerCase() !== 'other';
  });
  if (!categories.some(function (category) { return category.toLowerCase() === 'family'; })) {
    categories.push('Family');
  }
  if (categories.length > CATEGORY_CAPACITY) {
    throw new Error('The Dashboard supports up to ' + CATEGORY_CAPACITY + ' categories.');
  }

  const categoryValues = categories.map(function (category) { return [category]; });
  while (categoryValues.length < CATEGORY_CAPACITY) {
    categoryValues.push(['']);
  }
  dashboard.getRange(CATEGORY_START_ROW, 1, CATEGORY_CAPACITY, 1).setValues(categoryValues);
  getOrCreateSleepSheet_(spreadsheet);
  createDashboardSheet_();
  installCategoryEditTrigger_();
  return 'Sleep Log is ready. Family is available for new sessions; existing Other sessions were preserved.';
}

function setupTaskSummaryAndStatus() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  getSessionSegmentsSheet_();
  const sessionsSheet = getSessionsSheet_();
  const taskSummarySheet = ensureTaskSummarySheet_(spreadsheet);
  SpreadsheetApp.flush();
  return {
    statusColumn: SESSION_HEADERS[SESSION_HEADERS.length - 1],
    taskSummarySheet: taskSummarySheet.getName(),
    sessionRows: Math.max(0, sessionsSheet.getLastRow() - 1)
  };
}

function handleDashboardCategoryEdit(event) {
  if (!event || !event.range || typeof event.range.getSheet !== 'function') {
    return;
  }
  handleDashboardCategoryEdit_(event);
}

function handleDashboardCategoryEdit_(event) {
  if (!event || !event.range) {
    return;
  }

  const editedRange = event.range;
  const dashboard = editedRange.getSheet();
  if (dashboard.getName() !== DASHBOARD_SHEET_NAME) {
    return;
  }
  if (editedRange.getA1Notation() === 'B4' &&
      editedRange.getNumRows() === 1 &&
      editedRange.getNumColumns() === 1) {
    updateDashboardSummary_(dashboard);
    ensureDashboardAnalyticsLayout_(dashboard);
    SpreadsheetApp.flush();
    return;
  }

  const row = editedRange.getRow();
  if (editedRange.getColumn() !== 1 ||
      row < CATEGORY_START_ROW ||
      row >= CATEGORY_START_ROW + CATEGORY_CAPACITY ||
      editedRange.getNumRows() !== 1 ||
      editedRange.getNumColumns() !== 1) {
    return;
  }

  const oldCategory = event.oldValue === undefined ? '' : String(event.oldValue).trim();
  const newCategory = event.value === undefined ? '' : String(event.value).trim();
  const spreadsheet = event.source || SpreadsheetApp.openById(SPREADSHEET_ID);
  const restoreCategory = function (message) {
    editedRange.setValue(oldCategory);
    spreadsheet.toast(message, 'Category not changed', 5);
  };

  if (newCategory === oldCategory) {
    return;
  }
  if (!newCategory) {
    editedRange.setValue('');
    SpreadsheetApp.flush();
    spreadsheet.toast(
      'Removed from new-session choices. Existing sessions remain in the Sessions sheet.',
      'Category removed',
      5
    );
    return;
  }
  if (newCategory.length > 50) {
    restoreCategory('Category names must be 50 characters or fewer.');
    return;
  }

  const configuredValues = dashboard
    .getRange(CATEGORY_START_ROW, 1, CATEGORY_CAPACITY, 1)
    .getDisplayValues();
  const duplicate = configuredValues.some(function (values, index) {
    return index !== row - CATEGORY_START_ROW &&
      String(values[0]).trim().toLowerCase() === newCategory.toLowerCase();
  });
  if (duplicate) {
    restoreCategory('That category already exists. Choose a different name.');
    return;
  }

  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    if (oldCategory) {
      const sessions = getSessionsSheet_();
      const lastRow = sessions.getLastRow();
      if (lastRow >= 2) {
        sessions.getRange(2, 3, lastRow - 1, 1)
          .createTextFinder(oldCategory)
          .matchCase(true)
          .matchEntireCell(true)
          .replaceAllWith(newCategory);
      }
    }

    editedRange.setValue(newCategory);
    SpreadsheetApp.flush();
    spreadsheet.toast(
      oldCategory
        ? 'Existing sessions were kept and renamed to ' + newCategory + '.'
        : newCategory + ' is now available in the tracker.',
      'Category updated',
      5
    );
  } catch (error) {
    editedRange.setValue(oldCategory);
    SpreadsheetApp.flush();
    spreadsheet.toast('Could not update saved sessions: ' + error.message, 'Category update failed', 8);
    throw error;
  } finally {
    lock.releaseLock();
  }
}

function startSession_(payload) {
  const sessionInput = validateSessionInput_(payload);
  const requestedEstimateChangeCount = payload.sessionEstimateChangeCount === undefined
    ? null
    : validateEstimateChangeCount_(payload.sessionEstimateChangeCount);
  const sessionId = payload.sessionId === undefined
    ? Utilities.getUuid()
    : validateSessionId_(payload.sessionId);
  const taskId = payload.taskId === undefined
    ? sessionId
    : validateSessionId_(payload.taskId);
  const startTime = payload.startTime === undefined
    ? new Date()
    : parseClientTimestamp_(payload.startTime, 'start time');
  validateClientTimestampNotInFuture_(startTime, 'start time');
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    const sheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    backfillSessionSegments_(sheet, segmentsSheet);
    const segments = readSessionSegments_(segmentsSheet);
    const records = readSessionRecords_(sheet, segments);
    const existingSession = records.find(function (record) { return record.id === sessionId; });
    if (existingSession) {
      if (existingSession.activity !== sessionInput.activity ||
          (existingSession.details || '') !== (sessionInput.details || '') ||
          existingSession.category !== sessionInput.category ||
          (existingSession.timerMode || 'stopwatch') !== sessionInput.timerMode ||
          existingSession.taskId !== taskId) {
        throw new Error('This request ID is already associated with a different session.');
      }
      const desiredEstimateChangeCount = requestedEstimateChangeCount === null
        ? normalizeEstimateChangeCount_(existingSession.sessionEstimateChangeCount)
        : requestedEstimateChangeCount;
      if (existingSession.status === 'Completed' &&
          (estimatedSecondsForRecord_(existingSession) !== sessionInput.estimatedDurationSeconds ||
           desiredEstimateChangeCount !==
             normalizeEstimateChangeCount_(existingSession.sessionEstimateChangeCount))) {
        throw new Error('This request ID is already associated with a different session.');
      }
      if (estimatedSecondsForRecord_(existingSession) !== sessionInput.estimatedDurationSeconds ||
          desiredEstimateChangeCount !==
            normalizeEstimateChangeCount_(existingSession.sessionEstimateChangeCount)) {
        sheet.getRange(existingSession.rowNumber, 8).setValue(
          sessionInput.estimatedDurationMinutes === null
            ? ''
            : sessionInput.estimatedDurationMinutes
        );
        sheet.getRange(existingSession.rowNumber, 10).setValue(
          sessionInput.estimatedDurationSeconds === null
            ? ''
            : sessionInput.estimatedDurationSeconds
        );
        sheet.getRange(existingSession.rowNumber, 17).setValue(desiredEstimateChangeCount);
        writeSessionCalculatedFormulas_(sheet, existingSession.rowNumber, 1);
        ensureSessionEstimateChangeCounts_(sheet, sheet.getLastRow());
        SpreadsheetApp.flush();
        const refreshedRecord = readSessionRecords_(sheet, segments)
          .find(function (record) { return record.id === sessionId; });
        recordSessionSyncChange_(sessionId, refreshedRecord.status);
        return toSessionObject_(
          refreshedRecord,
          sessionSegmentsFor_(segments, sessionId)
        );
      }
      return toSessionObject_(
        existingSession,
        sessionSegmentsFor_(segments, sessionId)
      );
    }

    if (records.some(function (record) {
      return record.status === 'Active';
    })) {
      throw new Error('A session is already running. Pause it before starting another.');
    }

    const session = {
      id: sessionId,
      taskId: taskId,
      activity: sessionInput.activity,
      details: sessionInput.details,
      category: sessionInput.category,
      timerMode: sessionInput.timerMode,
      estimatedDurationMinutes: sessionInput.estimatedDurationMinutes,
      estimatedDurationSeconds: sessionInput.estimatedDurationSeconds,
      initialEstimatedDurationSeconds: initialEstimateSecondsForPayload_(
        payload,
        sessionInput.estimatedDurationSeconds
      ),
      sessionEstimateChangeCount: requestedEstimateChangeCount === null
        ? 0
        : requestedEstimateChangeCount,
      startTime: startTime.toISOString(),
      endTime: null,
      durationMinutes: null,
      date: Utilities.formatDate(startTime, TIME_ZONE, 'yyyy-MM-dd'),
      status: 'Active'
    };

    const taskEstimateChangeCount = records.reduce(function (total, record) {
      return String(record.taskId) === taskId
        ? total + normalizeEstimateChangeCount_(record.sessionEstimateChangeCount)
        : total;
    }, session.sessionEstimateChangeCount);
    sheet.appendRow([
      session.id,
      session.activity,
      session.category,
      startTime,
      '',
      '',
      spreadsheetDateValue_(session.date),
      session.estimatedDurationMinutes === null ? '' : session.estimatedDurationMinutes,
      session.timerMode,
      session.estimatedDurationSeconds === null ? '' : session.estimatedDurationSeconds,
      '',
      '',
      '',
      '',
      '',
      session.taskId,
      session.sessionEstimateChangeCount,
      taskEstimateChangeCount,
      session.initialEstimatedDurationSeconds === null
        ? ''
        : session.initialEstimatedDurationSeconds,
      session.details === null ? '' : session.details,
      '',
      ''
    ]);
    const row = sheet.getLastRow();
    sheet.getRange(row, 4).setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
    sheet.getRange(row, 7).setNumberFormat('yyyy-mm-dd');
    sheet.getRange(row, 17, 1, 2).setNumberFormat('0');
    writeSessionCalculatedFormulas_(sheet, row, 1);
    segmentsSheet.appendRow([session.id, session.category, startTime, '']);
    const segmentRow = segmentsSheet.getLastRow();
    segmentsSheet.getRange(segmentRow, 3).setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
    SpreadsheetApp.flush();
    recordSessionSyncChange_(session.id, 'Active');
    return toSessionObject_(Object.assign({}, session, {
      rowNumber: row,
      startTime: startTime,
      endTime: '',
      durationMinutes: '',
      estimatedDurationMinutes: sessionInput.estimatedDurationMinutes,
      estimatedDurationSeconds: sessionInput.estimatedDurationSeconds,
      sessionEstimateChangeCount: session.sessionEstimateChangeCount,
      taskEstimateChangeCount: taskEstimateChangeCount,
      timerMode: sessionInput.timerMode,
      taskId: taskId
    }), [{
      startTime: startTime,
      endTime: null
    }]);
  } finally {
    lock.releaseLock();
  }
}

function updateSessionEstimate_(sessionId, requestedEstimateSeconds) {
  validateSessionId_(sessionId);
  const estimatedDurationSeconds = Number(requestedEstimateSeconds);
  if (!Number.isInteger(estimatedDurationSeconds) ||
      estimatedDurationSeconds < 1 ||
      estimatedDurationSeconds > 24 * 60 * 60) {
    throw new Error('Estimated duration must be from 1 second to 24 hours.');
  }

  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    const sheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    backfillSessionSegments_(sheet, segmentsSheet);
    const segments = readSessionSegments_(segmentsSheet);
    const records = readSessionRecords_(sheet, segments);
    const record = records.find(function (item) { return item.id === sessionId; });
    if (!record) {
      throw new Error('The requested session was not found.');
    }
    if (record.status === 'Active') {
      throw new Error('Pause the session before changing its estimate.');
    }

    const previousEstimateSeconds = estimatedSecondsForRecord_(record);
    if (previousEstimateSeconds === estimatedDurationSeconds) {
      return toSessionObject_(
        record,
        sessionSegmentsFor_(segments, sessionId)
      );
    }

    const sessionEstimateChangeCount =
      normalizeEstimateChangeCount_(record.sessionEstimateChangeCount) +
      (previousEstimateSeconds === null ? 0 : 1);
    const initialEstimatedDurationSeconds =
      record.initialEstimatedDurationSeconds === '' ||
      record.initialEstimatedDurationSeconds === null ||
      record.initialEstimatedDurationSeconds === undefined
        ? normalizeEstimateChangeCount_(record.sessionEstimateChangeCount) === 0
          ? previousEstimateSeconds
          : null
        : Number(record.initialEstimatedDurationSeconds);
    sheet.getRange(record.rowNumber, 8).setValue(
      Math.floor(estimatedDurationSeconds / 60)
    );
    sheet.getRange(record.rowNumber, 10).setValue(estimatedDurationSeconds);
    sheet.getRange(record.rowNumber, 17).setValue(sessionEstimateChangeCount);
    if (initialEstimatedDurationSeconds !== null) {
      sheet.getRange(record.rowNumber, 19).setValue(initialEstimatedDurationSeconds);
    }
    writeSessionCalculatedFormulas_(sheet, record.rowNumber, 1);
    ensureSessionEstimateChangeCounts_(sheet, sheet.getLastRow());
    SpreadsheetApp.flush();
    recordSessionSyncChange_(sessionId, record.status);

    const updatedRecord = readSessionRecords_(sheet, segments)
      .find(function (item) { return item.id === sessionId; });
    return toSessionObject_(
      updatedRecord,
      sessionSegmentsFor_(segments, sessionId)
    );
  } finally {
    lock.releaseLock();
  }
}

function updateSessionInterruption_(sessionId, requestedInterruptionSeconds) {
  validateSessionId_(sessionId);
  const interruptionSeconds = Number(requestedInterruptionSeconds);
  if (!Number.isInteger(interruptionSeconds) || interruptionSeconds < 0) {
    throw new Error('Interruption must be a whole number of seconds and cannot be negative.');
  }

  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    const sheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    backfillSessionSegments_(sheet, segmentsSheet);
    const segments = readSessionSegments_(segmentsSheet);
    const records = readSessionRecords_(sheet, segments);
    const record = records.find(function (item) { return item.id === sessionId; });
    if (!record) {
      throw new Error('The requested session was not found.');
    }
    if (record.status !== 'Completed') {
      throw new Error('Only completed sessions can have their interruption changed.');
    }

    const startTime = toValidDate_(record.startTime, 'session start time');
    const endTime = toValidDate_(record.endTime, 'session end time');
    const totalSeconds = Math.floor(
      Math.max(0, endTime.getTime() - startTime.getTime()) / 1000
    );
    if (interruptionSeconds > totalSeconds) {
      throw new Error('Interruption cannot exceed the session total duration.');
    }

    const previousOverride = sessionInterruptionOverrideSeconds_(record);
    if (previousOverride === interruptionSeconds) {
      return toSessionObject_(record, sessionSegmentsFor_(segments, sessionId));
    }

    const targetSegments = sessionSegmentsFor_(segments, sessionId);
    const totalMinutes = totalSeconds / 60;
    const trackedMinutes = targetSegments.length > 0
      ? sessionElapsedMilliseconds_(targetSegments, endTime) / 60000
      : Math.max(0, Number(record.durationMinutes) || 0);
    const baselineSession = toSessionObject_(record, targetSegments);
    baselineSession.interruptionOverrideSeconds = null;
    baselineSession.durationMinutes = trackedMinutes;
    baselineSession.interruptionMinutes = Math.max(0, totalMinutes - trackedMinutes);
    const otherSessions = records.map(function (item) {
      return item.id === sessionId
        ? baselineSession
        : toSessionObject_(item, sessionSegmentsFor_(segments, item.id));
    });
    const netInterruptionMinutes = sessionInterruptionMinutes_(
      baselineSession,
      otherSessions
    );
    const otherActivityMinutes = Math.max(
      0,
      totalMinutes - trackedMinutes - netInterruptionMinutes
    );
    const boundedOtherActivityMinutes = Math.min(
      otherActivityMinutes,
      Math.max(0, totalMinutes - interruptionSeconds / 60)
    );
    const actualWorkMinutes = Math.max(
      0,
      totalMinutes - interruptionSeconds / 60 - boundedOtherActivityMinutes
    );
    sheet.getRange(record.rowNumber, 6).setValue(actualWorkMinutes);
    sheet.getRange(record.rowNumber, 6).setNumberFormat('0.00');
    sheet.getRange(record.rowNumber, 21).setValue(interruptionSeconds);
    writeSessionCalculatedFormulas_(sheet, record.rowNumber, 1);
    SpreadsheetApp.flush();
    recordSessionSyncChange_(sessionId, record.status);

    const updatedRecord = readSessionRecords_(sheet, segments)
      .find(function (item) { return item.id === sessionId; });
    return toSessionObject_(
      updatedRecord,
      sessionSegmentsFor_(segments, sessionId)
    );
  } finally {
    lock.releaseLock();
  }
}

function stopSession_(sessionId, requestedEndTime) {
  if (typeof sessionId !== 'string' || sessionId.trim() === '') {
    throw new Error('A session ID is required to stop a session.');
  }
  validateSessionId_(sessionId);

  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    const sheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    backfillSessionSegments_(sheet, segmentsSheet);
    const segmentRecords = readSessionSegments_(segmentsSheet);
    const records = readSessionRecords_(sheet, segmentRecords);
    const record = records.find(function (item) { return item.id === sessionId; });

    if (!record) {
      throw new Error('The requested session was not found.');
    }
    if (record.status === 'Completed') {
      syncCompletedSleepRecord_(record);
      return toSessionObject_(
        record,
        sessionSegmentsFor_(segmentRecords, sessionId)
      );
    }
    if (record.status !== 'Active' && record.status !== 'Paused') {
      throw new Error('The requested session is not active.');
    }

    const activeRecords = records.filter(function (item) {
      return item.status === 'Active';
    });
    if (activeRecords.length > 1 ||
        (record.status === 'Active' && activeRecords.length !== 1)) {
      throw new Error('The Sessions sheet does not contain exactly one running session.');
    }

    const endTime = requestedEndTime === undefined
      ? new Date()
      : parseClientTimestamp_(requestedEndTime, 'stop time');
    if (endTime.getTime() > Date.now() + 5 * 60 * 1000) {
      throw new Error('The stop time cannot be more than five minutes in the future.');
    }
    if (record.status === 'Active') {
      closeOpenSessionSegment_(segmentsSheet, sessionId, endTime);
    }
    const segments = sessionSegmentsFor_(readSessionSegments_(segmentsSheet), sessionId);
    const elapsedMilliseconds = segments.length > 0
      ? sessionElapsedMilliseconds_(segments, endTime)
      : endTime.getTime() - record.startTime.getTime();
    if (elapsedMilliseconds < 0) {
      throw new Error('The session start time is later than the current time.');
    }

    const durationMinutes = elapsedMilliseconds / 60000;
    const sessionDate = sessionDateFor_(record.category, record.startTime, endTime);
    sheet.getRange(record.rowNumber, 5, 1, 3).setValues([[
      endTime,
      durationMinutes,
      spreadsheetDateValue_(sessionDate)
    ]]);
    sheet.getRange(record.rowNumber, 5).setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
    sheet.getRange(record.rowNumber, 6).setNumberFormat('0.00');
    sheet.getRange(record.rowNumber, 7).setNumberFormat('yyyy-mm-dd');
    SpreadsheetApp.flush();

    const completedRecord = Object.assign({}, record, {
      endTime: endTime,
      durationMinutes: durationMinutes,
      date: sessionDate,
      status: 'Completed'
    });
    syncCompletedSleepRecord_(completedRecord);
    recordSessionSyncChange_(sessionId, 'Completed');
    return toSessionObject_(completedRecord, segments);
  } finally {
    lock.releaseLock();
  }
}

function deleteCompletedSessions_(sessionIds) {
  if (!Array.isArray(sessionIds) || sessionIds.length === 0 || sessionIds.length > 100) {
    throw new Error('Choose between 1 and 100 completed sessions to delete.');
  }

  const uniqueIds = Array.from(new Set(sessionIds));
  uniqueIds.forEach(validateSessionId_);
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    ensureDeletedBackupCleanupTrigger_();
    const sessionsSheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    const segmentRecords = readSessionSegments_(segmentsSheet);
    const records = readSessionRecords_(sessionsSheet, segmentRecords);
    const recordsById = new Map(records.map(function (record) {
      return [String(record.id), record];
    }));
    const recordsToDelete = uniqueIds.map(function (sessionId) {
      const record = recordsById.get(sessionId);
      if (!record) {
        return null;
      }
      if (record.status !== 'Completed') {
        throw new Error('Only completed sessions can be deleted.');
      }
      return record;
    }).filter(Boolean);
    const recognizedSessionIds = new Set(recordsToDelete.map(function (record) {
      return String(record.id);
    }));
    const existingBackupSheet = SpreadsheetApp.openById(SPREADSHEET_ID)
      .getSheetByName(DELETED_BACKUP_SHEET_NAME);
    if (existingBackupSheet && existingBackupSheet.getLastRow() >= 2) {
      const backupRows = existingBackupSheet.getRange(
        2,
        1,
        existingBackupSheet.getLastRow() - 1,
        DELETED_BACKUP_HEADERS.length
      ).getValues();
      const now = Date.now();
      backupRows.forEach(function (row) {
        if (row[2] === 'Sessions' &&
            deletedBackupTimestamp_(row[1]) > now &&
            uniqueIds.indexOf(String(row[3])) !== -1) {
          recognizedSessionIds.add(String(row[3]));
        }
      });
    }
    const missingSessionIds = uniqueIds.filter(function (sessionId) {
      return !recognizedSessionIds.has(sessionId);
    });

    const sessionIdSet = new Set(recognizedSessionIds);
    const segmentRowsToDelete = segmentRecords
      .filter(function (segment) { return sessionIdSet.has(segment.sessionId); })
      .map(function (segment) { return segment.rowNumber; });
    const sessionRowsToDelete = recordsToDelete.reduce(function (rowNumbers, record) {
      return rowNumbers.concat(record.duplicateRowNumbers || [record.rowNumber]);
    }, []);

    const sleepSessionIds = new Set(recordsToDelete
      .filter(function (record) {
        return String(record.category).toLowerCase() === 'sleep';
      })
      .map(function (record) { return String(record.id); }));
    let sleepSheet = null;
    let sleepRowsToDelete = [];
    if (sleepSessionIds.size > 0) {
      sleepSheet = SpreadsheetApp.openById(SPREADSHEET_ID)
        .getSheetByName(SLEEP_SHEET_NAME);
      if (sleepSheet && sleepSheet.getLastRow() >= 2) {
        sleepRowsToDelete = sleepSheet.getRange(
          2,
          1,
          sleepSheet.getLastRow() - 1,
          SLEEP_HEADERS.length
        )
          .getValues()
          .map(function (row, index) {
            return { rowNumber: index + 2, sessionId: String(row[5] || '') };
          })
          .filter(function (row) { return sleepSessionIds.has(row.sessionId); })
          .map(function (row) { return row.rowNumber; })
          .sort(function (a, b) { return b - a; });
      }
    }

    backupDeletedRows_(
      sessionsSheet,
      segmentsSheet,
      sleepSheet,
      recordsToDelete,
      segmentRowsToDelete,
      sleepRowsToDelete
    );
    deleteRowsInBatches_(segmentsSheet, segmentRowsToDelete);
    if (sleepSheet) {
      deleteRowsInBatches_(sleepSheet, sleepRowsToDelete);
    }
    deleteRowsInBatches_(
      sessionsSheet,
      sessionRowsToDelete
    );
    ensureSessionEstimateChangeCounts_(sessionsSheet, sessionsSheet.getLastRow());

    SpreadsheetApp.flush();
    recordSyncChanges_(uniqueIds.map(function (sessionID) {
      return { sessionID: sessionID, type: 'delete' };
    }));
    return {
      // Keep older clients compatible: every unique request is now reconciled.
      deletedCount: uniqueIds.length,
      alreadyAbsentCount: missingSessionIds.length
    };
  } finally {
    lock.releaseLock();
  }
}

function getOrCreateDeletedBackupSheet_() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  let sheet = spreadsheet.getSheetByName(DELETED_BACKUP_SHEET_NAME);
  if (!sheet) {
    sheet = spreadsheet.insertSheet(DELETED_BACKUP_SHEET_NAME);
  }
  if (sheet.getLastRow() === 0) {
    sheet.getRange(1, 1, 1, DELETED_BACKUP_HEADERS.length)
      .setValues([DELETED_BACKUP_HEADERS]);
  } else {
    const headers = sheet.getRange(1, 1, 1, DELETED_BACKUP_HEADERS.length).getValues()[0];
    if (!DELETED_BACKUP_HEADERS.every(function (header, index) {
      return headers[index] === header;
    })) {
      throw new Error('The Deleted Backup sheet headers do not match the required schema.');
    }
  }
  return sheet;
}

function backupDeletedRows_(
  sessionsSheet,
  segmentsSheet,
  sleepSheet,
  recordsToDelete,
  segmentRowsToDelete,
  sleepRowsToDelete
) {
  const now = new Date();
  const expiresAt = new Date(now);
  expiresAt.setMonth(expiresAt.getMonth() + 6);
  const backupRows = [];

  recordsToDelete.forEach(function (record) {
    const rawRow = sessionsSheet.getRange(
      record.rowNumber,
      1,
      1,
      SESSION_HEADERS.length
    ).getValues()[0];
    backupRows.push([
      now,
      expiresAt,
      'Sessions',
      String(record.id),
      JSON.stringify(rawRow)
    ]);
  });

  segmentRowsToDelete.forEach(function (rowNumber) {
    const rawRow = segmentsSheet.getRange(rowNumber, 1, 1, 4).getValues()[0];
    backupRows.push([
      now,
      expiresAt,
      'Session Segments',
      String(rawRow[0] || ''),
      JSON.stringify(rawRow)
    ]);
  });

  if (sleepSheet) {
    sleepRowsToDelete.forEach(function (rowNumber) {
      const rawRow = sleepSheet.getRange(rowNumber, 1, 1, SLEEP_HEADERS.length)
        .getValues()[0];
      backupRows.push([
        now,
        expiresAt,
        SLEEP_SHEET_NAME,
        String(rawRow[5] || ''),
        JSON.stringify(rawRow)
      ]);
    });
  }

  if (backupRows.length === 0) {
    return;
  }
  const backupSheet = getOrCreateDeletedBackupSheet_();
  const firstRow = backupSheet.getLastRow() + 1;
  backupSheet.getRange(
    firstRow,
    1,
    backupRows.length,
    DELETED_BACKUP_HEADERS.length
  ).setValues(backupRows);
}

function cleanupDeletedBackup_() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  const sheet = spreadsheet.getSheetByName(DELETED_BACKUP_SHEET_NAME);
  if (!sheet || sheet.getLastRow() < 2) {
    return;
  }
  const now = new Date();
  const rows = sheet.getRange(
    2,
    1,
    sheet.getLastRow() - 1,
    DELETED_BACKUP_HEADERS.length
  ).getValues();
  const rowsToDelete = rows
    .map(function (row, index) {
      const expiresAt = row[1] instanceof Date ? row[1] : new Date(row[1]);
      return { rowNumber: index + 2, expiresAt: expiresAt };
    })
    .filter(function (row) {
      return isFinite(row.expiresAt.getTime()) && row.expiresAt <= now;
    })
    .map(function (row) { return row.rowNumber; })
    .sort(function (a, b) { return b - a; });
  deleteRowsInBatches_(sheet, rowsToDelete);
  SpreadsheetApp.flush();
}

function getDeletedSessions_(requestedOffset) {
  const offset = requestedOffset === undefined || requestedOffset === null
    ? null
    : Number(requestedOffset);
  if (offset !== null && (!Number.isSafeInteger(offset) || offset < 0)) {
    throw new Error('The recently deleted page offset is invalid.');
  }
  const pageSize = 50;
  const backupSheet = getOrCreateDeletedBackupSheet_();
  if (backupSheet.getLastRow() < 2) {
    return {
      sessions: [],
      nextOffset: null,
      totalCount: 0,
      serverTime: new Date().toISOString()
    };
  }
  const rows = backupSheet.getRange(
    2,
    1,
    backupSheet.getLastRow() - 1,
    DELETED_BACKUP_HEADERS.length
  ).getValues();
  const sessionRowsById = latestDeletedSessionBackups_(rows);
  const segmentRowsById = new Map();
  const segmentSignaturesById = new Map();
  const entriesToBuild = Array.from(sessionRowsById.entries()).sort(function (a, b) {
    const aBackup = deletedBackupTimestamp_(a[1].row[0]);
    const bBackup = deletedBackupTimestamp_(b[1].row[0]);
    return String(bBackup).localeCompare(String(aBackup)) ||
      String(a[0]).localeCompare(String(b[0]));
  });
  const pageEntries = offset === null
    ? entriesToBuild
    : entriesToBuild.slice(offset, offset + pageSize);
  const pageSessionIDs = new Set(pageEntries.map(function (entry) {
    return String(entry[0]);
  }));
  rows.filter(function (row) {
    return row[2] === 'Session Segments';
  }).forEach(function (row) {
    const sessionId = String(row[3]);
    if (!pageSessionIDs.has(sessionId)) {
      return;
    }
    const sessionBackup = sessionRowsById.get(sessionId);
    if (!sessionBackup ||
        deletedBackupTimestamp_(row[0]) !== sessionBackup.backedUpAt) {
      return;
    }
    if (!segmentRowsById.has(sessionId)) {
      segmentRowsById.set(sessionId, []);
      segmentSignaturesById.set(sessionId, new Set());
    }
    const segment = JSON.parse(row[4]);
    const signatures = segmentSignaturesById.get(sessionId);
    if (!signatures.has(spreadsheetRowSignature_(segment))) {
      segmentRowsById.get(sessionId).push(segment);
      signatures.add(spreadsheetRowSignature_(segment));
    }
  });
  const sessions = pageEntries.map(function (entry) {
    const sessionId = entry[0];
    const backup = entry[1];
    const row = backup.row;
    const values = JSON.parse(row[4]);
    const recordId = String(values[0]);
    const record = {
      id: recordId,
      activity: apiStringValue_(values[1]),
      details: apiStringValue_(values[19]),
      category: apiStringValue_(values[2]),
      startTime: toValidDate_(
        values[3],
        'start time for deleted session ' + recordId
      ).toISOString(),
      endTime: values[4] === '' || values[4] === null || values[4] === undefined
        ? null
        : toValidDate_(
          values[4],
          'end time for deleted session ' + recordId
        ).toISOString(),
      durationMinutes: values[5] === '' || values[5] === null
        ? null
        : Number(values[5]),
      date: values[6],
      estimatedDurationMinutes: values[7] === '' || values[7] === null
        ? null
        : Number(values[7]),
      timerMode: values[8] === '' || values[8] === null || values[8] === undefined
        ? null
        : String(values[8]),
      estimatedDurationSeconds: values[9] === '' || values[9] === null
        ? null
        : Number(values[9]),
      taskId: apiStringValue_(
        values[15] === '' || values[15] === null || values[15] === undefined
          ? values[0]
          : values[15]
      ),
      sessionEstimateChangeCount: normalizeEstimateChangeCount_(values[16]),
      taskEstimateChangeCount: normalizeEstimateChangeCount_(values[17]),
      initialEstimatedDurationSeconds: values[18] === '' || values[18] === null
        ? null
        : Number(values[18]),
      interruptionOverrideSeconds: values[20] === '' ||
          values[20] === null || values[20] === undefined
        ? null
        : Number(values[20]),
      status: 'Completed',
      segments: (segmentRowsById.get(String(values[0])) || []).map(function (segment) {
        return {
          startTime: toValidDate_(
            segment[2],
            'segment start time for deleted session ' + recordId
          ).toISOString(),
          endTime: segment[3] === '' || segment[3] === null || segment[3] === undefined
            ? null
            : toValidDate_(
              segment[3],
              'segment end time for deleted session ' + recordId
            ).toISOString()
        };
      }),
      backedUpAt: toValidDate_(
        row[0],
        'backup time for deleted session ' + recordId
      ).toISOString(),
      expiresAt: row[1]
    };
    return record;
  });
  if (offset === null) {
    return {
      sessions: sessions,
      totalCount: sessions.length,
      serverTime: new Date().toISOString()
    };
  }
  const page = sessions;
  const nextOffset = offset + page.length < entriesToBuild.length
    ? offset + page.length
    : null;
  return {
    sessions: page,
    nextOffset: nextOffset,
    totalCount: sessions.length,
    serverTime: new Date().toISOString()
  };
}

function restoreDeletedSessions_(sessionIds) {
  return mutateDeletedBackupSessions_(sessionIds, true);
}

function permanentlyDeleteDeletedSessions_(sessionIds) {
  return mutateDeletedBackupSessions_(sessionIds, false);
}

function mutateDeletedBackupSessions_(sessionIds, restore) {
  if (!Array.isArray(sessionIds) || sessionIds.length === 0 || sessionIds.length > 100) {
    throw new Error('Choose between 1 and 100 deleted sessions.');
  }
  const sessionIdSet = new Set(sessionIds.map(String));
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);

  try {
    const backupSheet = getOrCreateDeletedBackupSheet_();
    if (backupSheet.getLastRow() < 2) {
      return { changedCount: 0 };
    }
    const rows = backupSheet.getRange(
      2,
      1,
      backupSheet.getLastRow() - 1,
      DELETED_BACKUP_HEADERS.length
    ).getValues();
    const matchingRows = rows.map(function (row, index) {
      return { rowNumber: index + 2, row: row };
    }).filter(function (item) {
      return sessionIdSet.has(String(item.row[3]));
    });
    if (matchingRows.length === 0) {
      return { changedCount: 0 };
    }

    const sessionRowsById = latestDeletedSessionBackups_(
      matchingRows.map(function (item) { return item.row; })
    );
    const missingSessionIds = Array.from(sessionIdSet).filter(function (sessionId) {
      return !sessionRowsById.has(sessionId);
    });
    if (missingSessionIds.length > 0) {
      throw new Error(
        'Some selected sessions were not found in the Deleted Backup: ' +
          missingSessionIds.join(', ')
      );
    }
    if (restore) {
      const sessionsSheet = getSessionsSheet_();
      const segmentsSheet = getSessionSegmentsSheet_();
      const sleepSheet = SpreadsheetApp.openById(SPREADSHEET_ID)
        .getSheetByName(SLEEP_SHEET_NAME);
      const existingSessionIds = readSessionIDsFromSheet_(sessionsSheet);
      const existingSegmentSignatures = new Set(
        readSheetRows_(segmentsSheet, SESSION_SEGMENTS_HEADERS.length)
          .map(spreadsheetRowSignature_)
      );
      const existingSleepSessionIds = new Set(
        readSheetRows_(sleepSheet, SLEEP_HEADERS.length)
          .map(function (row) { return String(row[5] || ''); })
          .filter(Boolean)
      );

      sessionRowsById.forEach(function (backup, sessionId) {
        if (!existingSessionIds.has(sessionId)) {
          const sessionValues = restoreBackupRow_(backup.row[4], [3, 4, 6]);
          while (sessionValues.length < SESSION_HEADERS.length) {
            sessionValues.push('');
          }
          sessionValues[16] = normalizeEstimateChangeCount_(sessionValues[16]);
          sessionValues[17] = normalizeEstimateChangeCount_(sessionValues[17]);
          const sessionRow = sessionsSheet.getLastRow() + 1;
          sessionsSheet.getRange(sessionRow, 1, 1, SESSION_HEADERS.length)
            .setValues([sessionValues]);
          sessionsSheet.getRange(sessionRow, 4)
            .setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
          sessionsSheet.getRange(sessionRow, 7).setNumberFormat('yyyy-mm-dd');
          sessionsSheet.getRange(sessionRow, 17, 1, 2).setNumberFormat('0');
          writeSessionCalculatedFormulas_(sessionsSheet, sessionRow, 1);
          existingSessionIds.add(sessionId);
        }

        const batchRows = matchingRows.filter(function (item) {
          return String(item.row[3]) === sessionId &&
            deletedBackupTimestamp_(item.row[0]) === backup.backedUpAt;
        });
        const segmentRows = uniqueSheetRows_(batchRows.filter(function (item) {
          return item.row[2] === 'Session Segments';
        }).map(function (item) {
          return restoreBackupRow_(item.row[4], [2, 3]);
        }));
        const missingSegmentRows = segmentRows.filter(function (row) {
          const signature = spreadsheetRowSignature_(row);
          if (existingSegmentSignatures.has(signature)) {
            return false;
          }
          existingSegmentSignatures.add(signature);
          return true;
        });
        if (missingSegmentRows.length > 0) {
          const firstSegmentRow = segmentsSheet.getLastRow() + 1;
          segmentsSheet.getRange(
            firstSegmentRow,
            1,
            missingSegmentRows.length,
            SESSION_SEGMENTS_HEADERS.length
          ).setValues(missingSegmentRows);
          segmentsSheet.getRange(firstSegmentRow, 3, missingSegmentRows.length, 2)
            .setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
        }

        const sleepRows = uniqueSheetRows_(batchRows.filter(function (item) {
          return item.row[2] === SLEEP_SHEET_NAME;
        }).map(function (item) {
          return restoreBackupRow_(item.row[4], [0, 1, 2]);
        })).filter(function (row) {
          const sleepSessionId = String(row[5] || '');
          if (!sleepSessionId || existingSleepSessionIds.has(sleepSessionId)) {
            return false;
          }
          existingSleepSessionIds.add(sleepSessionId);
          return true;
        });
        if (sleepSheet && sleepRows.length > 0) {
          const firstSleepRow = sleepSheet.getLastRow() + 1;
          sleepSheet.getRange(
            firstSleepRow,
            1,
            sleepRows.length,
            SLEEP_HEADERS.length
          ).setValues(sleepRows);
          sleepRows.forEach(function (row, index) {
            const restoredRow = firstSleepRow + index;
            sleepSheet.getRange(restoredRow, 1).setNumberFormat('yyyy-mm-dd');
            sleepSheet.getRange(restoredRow, 2, 1, 2)
              .setNumberFormat('yyyy-mm-dd h:mm AM/PM');
            sleepSheet.getRange(restoredRow, 4)
              .setFormula('=(C' + restoredRow + '-B' + restoredRow + ')*1440')
              .setNumberFormat('0');
            writeSleepAnalysisFormulas_(sleepSheet, restoredRow);
          });
        }
      });
      ensureSessionEstimateChangeCounts_(sessionsSheet, sessionsSheet.getLastRow());
    }

    deleteRowsInBatches_(
      backupSheet,
      matchingRows.map(function (item) { return item.rowNumber; })
    );
    SpreadsheetApp.flush();
    recordSyncChanges_(Array.from(sessionIdSet).map(function (sessionID) {
      return {
        sessionID: sessionID,
        type: restore ? 'upsert' : 'delete'
      };
    }));
    return { changedCount: sessionIdSet.size };
  } finally {
    lock.releaseLock();
  }
}

function latestDeletedSessionBackups_(rows) {
  const sessionRowsById = new Map();
  rows.forEach(function (row) {
    if (row[2] !== 'Sessions') {
      return;
    }
    const sessionId = String(row[3]);
    const backedUpAt = deletedBackupTimestamp_(row[0]);
    const previous = sessionRowsById.get(sessionId);
    if (!previous || backedUpAt >= previous.backedUpAt) {
      sessionRowsById.set(sessionId, { row: row, backedUpAt: backedUpAt });
    }
  });
  return sessionRowsById;
}

function deletedBackupTimestamp_(value) {
  const timestamp = value instanceof Date
    ? value.getTime()
    : new Date(value).getTime();
  return isFinite(timestamp) ? timestamp : 0;
}

function readSessionIDsFromSheet_(sheet) {
  return new Set(readSheetRows_(sheet, 1)
    .map(function (row) { return String(row[0] || ''); })
    .filter(Boolean));
}

function readSheetRows_(sheet, columnCount) {
  if (!sheet) {
    return [];
  }
  const lastRow = sheet.getLastRow();
  if (lastRow < 2) {
    return [];
  }
  return sheet.getRange(2, 1, lastRow - 1, columnCount).getValues();
}

function restoreBackupRow_(serializedRow, dateColumns) {
  const values = JSON.parse(serializedRow);
  dateColumns.forEach(function (column) {
    if (typeof values[column] !== 'string' || values[column] === '') {
      return;
    }
    const date = new Date(values[column]);
    if (isFinite(date.getTime())) {
      values[column] = date;
    }
  });
  return values;
}

function uniqueSheetRows_(rows) {
  const seen = new Set();
  return rows.filter(function (row) {
    const signature = spreadsheetRowSignature_(row);
    if (seen.has(signature)) {
      return false;
    }
    seen.add(signature);
    return true;
  });
}

function spreadsheetRowSignature_(values) {
  return JSON.stringify(values.map(function (value) {
    return value === null || value === undefined ? '' : value;
  }));
}

function ensureDeletedBackupCleanupTrigger_() {
  if (typeof ScriptApp === 'undefined') {
    return;
  }
  const hasCleanupTrigger = ScriptApp.getProjectTriggers().some(function (trigger) {
    return trigger.getHandlerFunction() === 'cleanupDeletedBackup_';
  });
  if (!hasCleanupTrigger) {
    ScriptApp.newTrigger('cleanupDeletedBackup_')
      .timeBased()
      .everyDays(1)
      .create();
  }
}

function deleteCompletedSessionInterval_(sessionId, requestedStart, requestedEnd) {
  validateSessionId_(sessionId);
  const intervalStart = parseClientTimestamp_(requestedStart, 'activity start time');
  const intervalEnd = parseClientTimestamp_(requestedEnd, 'activity end time');
  if (intervalEnd.getTime() <= intervalStart.getTime()) {
    throw new Error('The selected activity interval is invalid.');
  }

  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const sessionsSheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    backfillSessionSegments_(sessionsSheet, segmentsSheet);
    const segmentRecords = readSessionSegments_(segmentsSheet);
    const records = readSessionRecords_(sessionsSheet, segmentRecords);
    const record = records.find(function (item) { return String(item.id) === sessionId; });
    if (!record) {
      const orphanedSegments = segmentRecords.filter(function (segment) {
        return segment.sessionId === sessionId;
      });
      const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
      const sleepSheet = spreadsheet.getSheetByName(SLEEP_SHEET_NAME);
      const sleepRows = sleepRowsForSession_(sleepSheet, sessionId);
      if (orphanedSegments.length > 0 || sleepRows.length > 0) {
        backupSessionIntervalAudit_(
          sessionsSheet,
          segmentsSheet,
          sleepSheet,
          sessionId,
          null,
          orphanedSegments,
          intervalStart,
          intervalEnd,
          sleepRows
        );
      }
      deleteRowsInBatches_(segmentsSheet, orphanedSegments.map(function (segment) {
        return segment.rowNumber;
      }));
      deleteRowsInBatches_(sleepSheet, sleepRows.map(function (row) {
        return row.rowNumber;
      }));
      SpreadsheetApp.flush();
      recordSyncChanges_([{ sessionID: sessionId, type: 'delete' }]);
      return { deleted: true, session: null };
    }
    if (record.status !== 'Completed') {
      throw new Error('Only completed activity intervals can be deleted.');
    }

    const sessionSegments = sessionSegmentsFor_(segmentRecords, sessionId);
    const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
    const sleepSheet = String(record.category).toLowerCase() === 'sleep'
      ? spreadsheet.getSheetByName(SLEEP_SHEET_NAME)
      : null;
    const sleepRows = sleepRowsForSession_(sleepSheet, sessionId);
    const target = sessionSegments.find(function (segment) {
      return segment.endTime &&
        intervalStart.getTime() >= segment.startTime.getTime() &&
        intervalEnd.getTime() <= segment.endTime.getTime();
    });
    if (!target) {
      if (sessionSegments.length === 0) {
        backupCompletedSessionIntervalRemoval_(
          sessionsSheet,
          segmentsSheet,
          sleepSheet,
          record,
          sessionSegments,
          sleepRows
        );
        deleteRowsInBatches_(sessionsSheet, [record.rowNumber]);
        ensureSessionEstimateChangeCounts_(sessionsSheet, sessionsSheet.getLastRow());
        deleteRowsInBatches_(sleepSheet, sleepRows.map(function (row) {
          return row.rowNumber;
        }));
        SpreadsheetApp.flush();
        recordSyncChanges_([{ sessionID: sessionId, type: 'delete' }]);
        return { deleted: true, session: null };
      }
      const updatedSession = updateCompletedSessionAfterIntervalDeletion_(
        sessionsSheet,
        record,
        sessionSegments
      );
      recordSyncChanges_([{ sessionID: sessionId, type: 'upsert' }]);
      return {
        deleted: true,
        session: updatedSession
      };
    }

    const targetStart = target.startTime.getTime();
    const targetEnd = target.endTime.getTime();
    const selectedStart = intervalStart.getTime();
    const selectedEnd = intervalEnd.getTime();
    if (sessionSegments.length === 1 &&
        selectedStart === targetStart &&
        selectedEnd === targetEnd) {
      backupCompletedSessionIntervalRemoval_(
        sessionsSheet,
        segmentsSheet,
        sleepSheet,
        record,
        sessionSegments,
        sleepRows
      );
    } else {
      backupSessionIntervalAudit_(
        sessionsSheet,
        segmentsSheet,
        sleepSheet,
        sessionId,
        record,
        sessionSegments,
        intervalStart,
        intervalEnd,
        sleepRows
      );
    }

    let rowsToDelete = [];
    if (selectedStart === targetStart && selectedEnd === targetEnd) {
      rowsToDelete = [target.rowNumber];
    } else if (selectedStart === targetStart) {
      segmentsSheet.getRange(target.rowNumber, 3).setValue(intervalEnd);
    } else if (selectedEnd === targetEnd) {
      segmentsSheet.getRange(target.rowNumber, 4).setValue(intervalStart);
    } else {
      segmentsSheet.getRange(target.rowNumber, 4).setValue(intervalStart);
      const insertedRow = segmentsSheet.getLastRow() + 1;
      segmentsSheet.getRange(insertedRow, 1, 1, SESSION_SEGMENTS_HEADERS.length)
        .setValues([[
          target.sessionId,
          target.category,
          intervalEnd,
          target.endTime
        ]]);
      segmentsSheet.getRange(insertedRow, 3, 1, 2)
        .setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
    }

    deleteRowsInBatches_(segmentsSheet, rowsToDelete);
    const remainingSegments = sessionSegmentsFor_(
      readSessionSegments_(segmentsSheet),
      sessionId
    );
    if (remainingSegments.length === 0) {
      deleteRowsInBatches_(sessionsSheet, [record.rowNumber]);
      ensureSessionEstimateChangeCounts_(sessionsSheet, sessionsSheet.getLastRow());
      deleteSleepRecordsForSession_(sessionId);
      SpreadsheetApp.flush();
      recordSyncChanges_([{ sessionID: sessionId, type: 'delete' }]);
      return { deleted: true, session: null };
    }

    const updatedSession = updateCompletedSessionAfterIntervalDeletion_(
      sessionsSheet,
      record,
      remainingSegments
    );
    recordSyncChanges_([{ sessionID: sessionId, type: 'upsert' }]);
    return {
      deleted: true,
      session: updatedSession
    };
  } finally {
    lock.releaseLock();
  }
}

function sleepRowsForSession_(sleepSheet, sessionId) {
  if (!sleepSheet || sleepSheet.getLastRow() < 2) {
    return [];
  }
  return sleepSheet.getRange(
    2,
    1,
    sleepSheet.getLastRow() - 1,
    SLEEP_HEADERS.length
  ).getValues()
    .map(function (values, index) {
      return { rowNumber: index + 2, values: values };
    })
    .filter(function (row) {
      return String(row.values[5] || '') === String(sessionId);
    });
}

function backupCompletedSessionIntervalRemoval_(
  sessionsSheet,
  segmentsSheet,
  sleepSheet,
  record,
  sessionSegments,
  sleepRows
) {
  ensureDeletedBackupCleanupTrigger_();
  backupDeletedRows_(
    sessionsSheet,
    segmentsSheet,
    sleepSheet,
    [record],
    sessionSegments.map(function (segment) { return segment.rowNumber; }),
    sleepRows.map(function (row) { return row.rowNumber; })
  );
}

function backupSessionIntervalAudit_(
  sessionsSheet,
  segmentsSheet,
  sleepSheet,
  sessionId,
  record,
  sessionSegments,
  intervalStart,
  intervalEnd,
  sleepRows
) {
  ensureDeletedBackupCleanupTrigger_();
  const now = new Date();
  const expiresAt = new Date(now);
  expiresAt.setMonth(expiresAt.getMonth() + 6);
  const sessionValues = record
    ? sessionsSheet.getRange(
      record.rowNumber,
      1,
      1,
      SESSION_HEADERS.length
    ).getValues()[0]
    : null;
  const segmentValues = sessionSegments.map(function (segment) {
    return segmentsSheet.getRange(segment.rowNumber, 1, 1, SESSION_SEGMENTS_HEADERS.length)
      .getValues()[0];
  });
  const snapshot = {
    schemaVersion: 1,
    requestedInterval: {
      startTime: intervalStart.toISOString(),
      endTime: intervalEnd.toISOString()
    },
    session: sessionValues,
    segments: segmentValues,
    sleepRecords: sleepRows.map(function (row) { return row.values; })
  };
  const backupSheet = getOrCreateDeletedBackupSheet_();
  const backupRow = backupSheet.getLastRow() + 1;
  backupSheet.getRange(backupRow, 1, 1, DELETED_BACKUP_HEADERS.length)
    .setValues([[
      now,
      expiresAt,
      record ? 'Session Interval Deletion' : 'Orphaned Session Data Cleanup',
      String(sessionId),
      JSON.stringify(snapshot)
    ]]);
}

function updateCompletedSessionAfterIntervalDeletion_(sessionsSheet, record, segments) {
  const newStart = segments[0].startTime;
  const newEnd = segments[segments.length - 1].endTime;
  if (!newEnd) {
    throw new Error('A completed session interval cannot remain open.');
  }
  const durationMinutes = sessionElapsedMilliseconds_(segments, newEnd) / 60000;
  const sessionDate = sessionDateFor_(record.category, newStart, newEnd);
  sessionsSheet.getRange(record.rowNumber, 4, 1, 4).setValues([[
    newStart,
    newEnd,
    durationMinutes,
    spreadsheetDateValue_(sessionDate)
  ]]);
  sessionsSheet.getRange(record.rowNumber, 4, 1, 2)
    .setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  sessionsSheet.getRange(record.rowNumber, 6).setNumberFormat('0.00');
  sessionsSheet.getRange(record.rowNumber, 7).setNumberFormat('yyyy-mm-dd');
  writeSessionCalculatedFormulas_(sessionsSheet, record.rowNumber, 1);
  SpreadsheetApp.flush();

  const updatedRecord = Object.assign({}, record, {
    startTime: newStart,
    endTime: newEnd,
    durationMinutes: durationMinutes,
    date: sessionDate,
    status: 'Completed'
  });
  syncCompletedSleepRecord_(updatedRecord);
  return toSessionObject_(updatedRecord, segments);
}

function deleteSleepRecordsForSession_(sessionId) {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  const sheet = spreadsheet.getSheetByName(SLEEP_SHEET_NAME);
  if (!sheet || sheet.getLastRow() < 2) {
    return;
  }
  const rowsToDelete = sheet.getRange(2, 1, sheet.getLastRow() - 1, SLEEP_HEADERS.length)
    .getValues()
    .map(function (row, index) {
      return { rowNumber: index + 2, sessionId: String(row[5] || '') };
    })
    .filter(function (row) { return row.sessionId === sessionId; })
    .map(function (row) { return row.rowNumber; });
  deleteRowsInBatches_(sheet, rowsToDelete);
}

function deleteRowsInBatches_(sheet, rowNumbers) {
  const rows = Array.from(new Set(rowNumbers)).sort(function (a, b) { return a - b; });
  if (rows.length === 0) {
    return;
  }

  const ranges = [];
  let startRow = rows[0];
  let endRow = startRow;
  for (let index = 1; index < rows.length; index += 1) {
    if (rows[index] === endRow + 1) {
      endRow = rows[index];
      continue;
    }
    ranges.push({ startRow: startRow, rowCount: endRow - startRow + 1 });
    startRow = rows[index];
    endRow = startRow;
  }
  ranges.push({ startRow: startRow, rowCount: endRow - startRow + 1 });

  ranges.reverse().forEach(function (range) {
    sheet.deleteRows(range.startRow, range.rowCount);
  });
}

function readSessionRecords_(sheet, sessionSegments, requestedSessionIDs) {
  const sessionsSheet = sheet || getSessionsSheet_();
  const lastRow = sessionsSheet.getLastRow();
  if (lastRow < 2) {
    return [];
  }

  const segmentsBySessionId = new Map();
  (sessionSegments || []).forEach(function (segment) {
    if (!segmentsBySessionId.has(segment.sessionId)) {
      segmentsBySessionId.set(segment.sessionId, []);
    }
    segmentsBySessionId.get(segment.sessionId).push(segment);
  });

  let rows;
  if (Array.isArray(requestedSessionIDs)) {
    const idRange = sessionsSheet.getRange(2, 1, lastRow - 1, 1);
    rows = requestedSessionIDs.reduce(function (matches, sessionId) {
      idRange.createTextFinder(String(sessionId))
        .matchEntireCell(true)
        .findAll()
        .forEach(function (match) {
          const rowNumber = match.getRow();
          matches.push({
            rowNumber: rowNumber,
            values: sessionsSheet.getRange(
              rowNumber,
              1,
              1,
              SESSION_HEADERS.length
            ).getValues()[0]
          });
        });
      return matches;
    }, []);
  } else {
    rows = sessionsSheet.getRange(2, 1, lastRow - 1, SESSION_HEADERS.length)
      .getValues()
      .map(function (values, index) {
        return { rowNumber: index + 2, values: values };
      });
  }

  const records = rows
    .map(function (row) {
      const values = row.values;
      const record = {
        rowNumber: row.rowNumber,
        id: values[0],
        activity: values[1],
        details: values[19],
        category: values[2],
        startTime: values[3],
        endTime: values[4],
        durationMinutes: values[5],
        date: values[6],
        estimatedDurationMinutes: values[7],
        timerMode: values[8],
        estimatedDurationSeconds: values[9],
        sessionEstimateChangeCount: values[16],
        taskEstimateChangeCount: values[17],
        initialEstimatedDurationSeconds: values[18],
        interruptionOverrideSeconds: values[20],
        taskId: values[15] === '' || values[15] === null || values[15] === undefined
          ? String(values[0])
          : String(values[15]),
        rawValues: values
      };
      const segments = segmentsBySessionId.get(String(record.id)) || [];
      record.status = sessionStatusFrom_(record, segments);
      return record;
    })
    .filter(function (record) {
      return record.id !== '' && record.id !== null;
    });
  const recordsById = new Map();
  records.forEach(function (record) {
    const sessionId = String(record.id);
    const existing = recordsById.get(sessionId);
    if (!existing) {
      record.duplicateRowNumbers = [record.rowNumber];
      recordsById.set(sessionId, record);
      return;
    }
    if (spreadsheetRowSignature_(existing.rawValues) !==
        spreadsheetRowSignature_(record.rawValues)) {
      throw new Error(
        'The Sessions sheet contains conflicting duplicate Session ID "' +
          sessionId + '" in rows ' + existing.rowNumber + ' and ' +
          record.rowNumber + '.'
      );
    }
    existing.duplicateRowNumbers.push(record.rowNumber);
  });
  return Array.from(recordsById.values());
}

function sessionStatusFrom_(record, sessionSegments) {
  if (record.endTime !== '' && record.endTime !== null && record.endTime !== undefined) {
    return 'Completed';
  }
  if (sessionSegments.length > 0) {
    return sessionSegments[sessionSegments.length - 1].endTime ? 'Paused' : 'Active';
  }
  return record.durationMinutes !== '' &&
      record.durationMinutes !== null &&
      record.durationMinutes !== undefined
    ? 'Paused'
    : 'Active';
}

function sessionInterruptionOverrideSeconds_(session) {
  if (!session ||
      session.interruptionOverrideSeconds === '' ||
      session.interruptionOverrideSeconds === null ||
      session.interruptionOverrideSeconds === undefined) {
    return null;
  }
  const seconds = Number(session.interruptionOverrideSeconds);
  return Number.isInteger(seconds) && seconds >= 0 ? seconds : null;
}

function toSessionObject_(record, sessionSegments) {
  const startTime = toValidDate_(
    record.startTime,
    'start time for session ' + record.id
  );
  const isActive = record.status === 'Active' || record.status === 'Paused';
  const endTime = isActive || record.endTime === '' || record.endTime === null
    ? null
    : toValidDate_(record.endTime, 'end time for session ' + record.id);
  const segments = sessionSegments || [];
  const totalElapsedMilliseconds = Math.max(
    0,
    (endTime || new Date()).getTime() - startTime.getTime()
  );
  const interruptionOverrideSeconds = sessionInterruptionOverrideSeconds_(record);
  const boundedInterruptionOverrideSeconds = interruptionOverrideSeconds === null
    ? null
    : Math.min(
      interruptionOverrideSeconds,
      Math.floor(totalElapsedMilliseconds / 1000)
    );
  const durationMinutes = isActive
    ? sessionElapsedMilliseconds_(segments, new Date()) / 60000
    : boundedInterruptionOverrideSeconds !== null
      ? Math.min(
        Math.max(0, Number(record.durationMinutes) || 0),
        Math.max(
          0,
          totalElapsedMilliseconds / 60000 -
            boundedInterruptionOverrideSeconds / 60
        )
      )
    : record.durationMinutes === '' || record.durationMinutes === null
      ? null
      : Number(record.durationMinutes);
  const estimatedDurationSeconds = record.estimatedDurationSeconds === '' ||
      record.estimatedDurationSeconds === null ||
      record.estimatedDurationSeconds === undefined
    ? (record.estimatedDurationMinutes === '' ||
       record.estimatedDurationMinutes === null ||
       record.estimatedDurationMinutes === undefined
      ? null
      : Number(record.estimatedDurationMinutes) * 60)
    : Number(record.estimatedDurationSeconds);
  const estimatedDurationMinutes = estimatedDurationSeconds === null
    ? null
    : Math.floor(estimatedDurationSeconds / 60);
  const sessionEstimateChangeCount = normalizeEstimateChangeCount_(
    record.sessionEstimateChangeCount
  );
  const initialEstimatedDurationSeconds =
    record.initialEstimatedDurationSeconds === '' ||
    record.initialEstimatedDurationSeconds === null ||
    record.initialEstimatedDurationSeconds === undefined
      ? sessionEstimateChangeCount === 0
        ? estimatedDurationSeconds
        : null
      : Number(record.initialEstimatedDurationSeconds);
  const date = record.date instanceof Date
    ? Utilities.formatDate(record.date, TIME_ZONE, 'yyyy-MM-dd')
    : String(record.date);

  return {
    id: String(record.id),
    taskId: String(record.taskId || record.id),
    activity: String(record.activity),
    details: record.details ? String(record.details) : null,
    category: String(record.category),
    startTime: startTime.toISOString(),
    endTime: endTime ? endTime.toISOString() : null,
    durationMinutes: durationMinutes,
    estimatedDurationMinutes: estimatedDurationMinutes,
    estimatedDurationSeconds: estimatedDurationSeconds,
    initialEstimatedDurationSeconds: initialEstimatedDurationSeconds,
    sessionEstimateChangeCount: sessionEstimateChangeCount,
    taskEstimateChangeCount: normalizeEstimateChangeCount_(
      record.taskEstimateChangeCount
    ),
    interruptionOverrideSeconds: boundedInterruptionOverrideSeconds,
    timerMode: record.timerMode === 'timer' ? 'timer' : 'stopwatch',
    interruptionMinutes: boundedInterruptionOverrideSeconds !== null
      ? boundedInterruptionOverrideSeconds / 60
      : Math.max(0, totalElapsedMilliseconds / 60000 - (durationMinutes || 0)),
    date: date,
    status: String(record.status),
    isPaused: record.status === 'Paused',
    segments: segments.map(function (segment) {
      return {
        startTime: segment.startTime.toISOString(),
        endTime: segment.endTime ? segment.endTime.toISOString() : null
      };
    })
  };
}

function toValidDate_(value, label) {
  if (value === '' || value === null || value === undefined ||
      (typeof value === 'string' && value.trim() === '')) {
    throw new Error('The ' + label + ' is invalid.');
  }
  const date = value instanceof Date
    ? value
    : typeof value === 'number'
      ? new Date(Date.UTC(1899, 11, 30) + value * 24 * 60 * 60 * 1000)
      : new Date(value);
  if (isNaN(date.getTime())) {
    throw new Error('The ' + label + ' is invalid.');
  }
  return date;
}

function apiStringValue_(value) {
  return value === null || value === undefined ? '' : String(value);
}

function getSessionsSheet_() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  const sheet = spreadsheet.getSheetByName(SESSIONS_SHEET_NAME);
  if (!sheet) {
    throw new Error('The required Sessions sheet was not found.');
  }

  const legacyHeaderCount = 7;
  const headerProbeWidth = Math.max(sheet.getLastColumn(), SESSION_HEADERS.length + 1);
  const headerProbe = sheet.getRange(1, 1, 1, headerProbeWidth).getValues()[0];
  if (headerProbe[7] === 'Status') {
    if (!SESSION_HEADERS.slice(0, legacyHeaderCount)
      .every(function (header, index) { return headerProbe[index] === header; })) {
      throw new Error('The Sessions sheet headers do not match the required schema.');
    }
    const previousMetadataHeaders = [
      'Estimated Duration in Minutes',
      'Timer Mode',
      'Estimated Duration in Seconds'
    ];
    previousMetadataHeaders.forEach(function (expectedHeader, index) {
      const currentHeader = headerProbe[index + 8];
      if (currentHeader !== '' && currentHeader !== null && currentHeader !== expectedHeader) {
        throw new Error('The Sessions sheet metadata columns do not match the required schema.');
      }
    });
    sheet.deleteColumn(8);
  }

  const headers = sheet.getRange(1, 1, 1, SESSION_HEADERS.length).getValues()[0];
  const legacyHeadersMatch = SESSION_HEADERS.slice(0, legacyHeaderCount)
    .every(function (header, index) { return headers[index] === header; });
  if (!legacyHeadersMatch) {
    throw new Error('The Sessions sheet headers do not match the required schema.');
  }

  const extraHeaders = SESSION_HEADERS.slice(legacyHeaderCount);
  const existingExtraHeaders = headers.slice(legacyHeaderCount);
  let firstMissingHeader = -1;
  for (let index = 0; index < extraHeaders.length; index += 1) {
    const currentHeader = existingExtraHeaders[index];
    if (currentHeader === extraHeaders[index] && firstMissingHeader === -1) {
      continue;
    }
    if ((currentHeader === '' || currentHeader === null) && firstMissingHeader === -1) {
      firstMissingHeader = index;
      continue;
    }
    if (firstMissingHeader !== -1 &&
        (currentHeader === '' || currentHeader === null)) {
      continue;
    }
    throw new Error('The Sessions sheet metadata columns do not match the required schema.');
  }

  if (firstMissingHeader !== -1) {
    if (sheet.getLastRow() > 1) {
      const metadataRows = sheet.getRange(
        2,
        legacyHeaderCount + firstMissingHeader + 1,
        sheet.getLastRow() - 1,
        extraHeaders.length - firstMissingHeader
      ).getValues();
      const hasExistingMetadata = metadataRows.some(function (row) {
        return row.some(function (value) { return value !== '' && value !== null; });
      });
      if (hasExistingMetadata) {
        throw new Error('The Sessions metadata columns contain existing data and were left unchanged.');
      }
    }

    const extraHeaderRange = sheet.getRange(
      1,
      legacyHeaderCount + firstMissingHeader + 1,
      1,
      extraHeaders.length - firstMissingHeader
    );
    extraHeaderRange.setValues([extraHeaders.slice(firstMissingHeader)]);
    extraHeaderRange.setFontWeight('bold');
    extraHeaderRange.setBackground('#edf1f4');
    for (let index = firstMissingHeader; index < extraHeaders.length; index += 1) {
      sheet.setColumnWidth(
        legacyHeaderCount + index + 1,
        extraHeaders[index].length > 32 ? 225 : 175
      );
    }
    if (sheet.getLastRow() > 1) {
      sheet.getRange(2, legacyHeaderCount + 1, sheet.getLastRow() - 1, 1)
        .setNumberFormat('0');
      sheet.getRange(2, legacyHeaderCount + 3, sheet.getLastRow() - 1, 1)
        .setNumberFormat('0');
    }
  }

  const lastRow = sheet.getLastRow();
  if (lastRow > 1) {
    normalizeDateColumn_(sheet, 4, lastRow, 'session start time', false);
    normalizeDateColumn_(sheet, 5, lastRow, 'session end time', false);
    normalizeDateColumn_(sheet, 7, lastRow, 'session date', true);
    setNumberFormatOnce_(
      sheet,
      sheet.getRange('D:E'),
      'yyyy-mm-dd h:mm:ss AM/PM',
      'sessions-date-time'
    );
    setNumberFormatOnce_(
      sheet,
      sheet.getRange('G:G'),
      'yyyy-mm-dd',
      'sessions-date'
    );
    writeSessionCalculatedFormulas_(sheet, 2, lastRow - 1);
    backfillSessionTaskIDs_(sheet, lastRow);
    ensureSessionEstimateChangeCounts_(sheet, lastRow);
  }
  return sheet;
}

function normalizeDateColumn_(sheet, column, lastRow, label, dateOnly) {
  const rowCount = lastRow - 1;
  if (rowCount <= 0) {
    return;
  }

  const range = sheet.getRange(2, column, rowCount, 1);
  const changedRows = [];
  const normalized = range.getValues().map(function (row, index) {
    const value = row[0];
    if (typeof value !== 'string' || value.trim() === '') {
      return [value];
    }

    const trimmed = value.trim();
    const parsedDate = dateOnly
      ? dateOnlyCellValue_(trimmed, label + ' in row ' + (index + 2))
      : dateTimeCellValue_(trimmed, label + ' in row ' + (index + 2));
    changedRows.push(index);
    return [parsedDate];
  });
  writeChangedRowGroups_(sheet, 2, column, normalized, changedRows);
}

function writeChangedRowGroups_(sheet, firstRow, firstColumn, values, changedRows) {
  if (changedRows.length === 0) {
    return;
  }
  let groupStart = changedRows[0];
  let groupEnd = groupStart;
  for (let index = 1; index <= changedRows.length; index += 1) {
    const rowIndex = changedRows[index];
    if (rowIndex === groupEnd + 1) {
      groupEnd = rowIndex;
      continue;
    }
    const groupValues = values.slice(groupStart, groupEnd + 1);
    sheet.getRange(
      firstRow + groupStart,
      firstColumn,
      groupValues.length,
      groupValues[0].length
    ).setValues(groupValues);
    groupStart = rowIndex;
    groupEnd = rowIndex;
  }
}

function setNumberFormatOnce_(sheet, range, format, key) {
  const properties = typeof PropertiesService === 'undefined'
    ? null
    : PropertiesService.getScriptProperties();
  const propertyKey = 'sheet-format:' + SPREADSHEET_ID + ':' + key;
  if (properties && properties.getProperty(propertyKey) === '1') {
    return;
  }
  range.setNumberFormat(format);
  if (properties) {
    properties.setProperty(propertyKey, '1');
  }
}

function spreadsheetDateValue_(value) {
  const date = value instanceof Date
    ? Utilities.formatDate(value, TIME_ZONE, 'yyyy-MM-dd')
    : String(value);
  return dateOnlyCellValue_(date, 'session date');
}

function dateOnlyCellValue_(value, label) {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);
  if (!match) {
    return toValidDate_(value, label);
  }
  const year = Number(match[1]);
  const month = Number(match[2]) - 1;
  const day = Number(match[3]);
  const validationDate = new Date(Date.UTC(year, month, day));
  if (validationDate.getUTCFullYear() !== year ||
      validationDate.getUTCMonth() !== month ||
      validationDate.getUTCDate() !== day) {
    throw new Error('The ' + label + ' is invalid.');
  }
  return Utilities.parseDate(value, TIME_ZONE, 'yyyy-MM-dd');
}

function dateTimeCellValue_(value, label) {
  const localDateTime = /^(\d{4}-\d{2}-\d{2})[ T](\d{2}:\d{2})(?::(\d{2})(?:\.(\d{1,3}))?)?$/
    .exec(value);
  if (!localDateTime) {
    return toValidDate_(value, label);
  }

  const hasSeconds = Boolean(localDateTime[3]);
  const format = hasSeconds ? 'yyyy-MM-dd HH:mm:ss' : 'yyyy-MM-dd HH:mm';
  const dateText = localDateTime[1] + ' ' + localDateTime[2] +
    (hasSeconds ? ':' + localDateTime[3] : '');
  const date = Utilities.parseDate(dateText, TIME_ZONE, format);
  if (localDateTime[4]) {
    date.setMilliseconds(Number((localDateTime[4] + '00').slice(0, 3)));
  }
  return date;
}

function ensureSessionEstimateChangeCounts_(sheet, lastRow) {
  const rowCount = lastRow - 1;
  if (rowCount <= 0) {
    return;
  }

  const sessionIds = sheet.getRange(2, 1, rowCount, 1).getValues();
  const taskIds = sheet.getRange(2, 16, rowCount, 1).getValues();
  const storedCounts = sheet.getRange(2, 17, rowCount, 1).getValues();
  const storedTaskCounts = sheet.getRange(2, 18, rowCount, 1).getValues();
  const taskTotals = new Map();
  const sessionCounts = storedCounts.map(function (row, index) {
    const count = normalizeEstimateChangeCount_(row[0]);
    const taskId = String(taskIds[index][0] || sessionIds[index][0]);
    taskTotals.set(taskId, (taskTotals.get(taskId) || 0) + count);
    return count;
  });
  const values = sessionCounts.map(function (sessionCount, index) {
    const taskId = String(taskIds[index][0] || sessionIds[index][0]);
    return [sessionCount, taskTotals.get(taskId) || 0];
  });
  const changedRows = values.reduce(function (changed, row, index) {
    if (typeof storedCounts[index][0] !== 'number' ||
        storedCounts[index][0] !== row[0] ||
        typeof storedTaskCounts[index][0] !== 'number' ||
        storedTaskCounts[index][0] !== row[1]) {
      changed.push(index);
    }
    return changed;
  }, []);
  writeChangedRowGroups_(sheet, 2, 17, values, changedRows);
  setNumberFormatOnce_(
    sheet,
    sheet.getRange(2, 17, rowCount, 2),
    '0',
    'estimate-change-counts'
  );
}

function normalizeEstimateChangeCount_(value) {
  const count = Number(value);
  return Number.isInteger(count) && count >= 0 ? count : 0;
}

function validateEstimateChangeCount_(value) {
  const count = Number(value);
  if (!Number.isInteger(count) || count < 0) {
    throw new Error('Estimate change counts must be non-negative whole numbers.');
  }
  return count;
}

function backfillSessionTaskIDs_(sheet, lastRow) {
  const rowCount = lastRow - 1;
  if (rowCount <= 0) {
    return;
  }
  const sessionIds = sheet.getRange(2, 1, rowCount, 1).getValues();
  const taskIdColumn = SESSION_HEADERS.indexOf('Task ID') + 1;
  const taskIds = sheet.getRange(2, taskIdColumn, rowCount, 1).getValues();
  const changedRows = [];
  const values = taskIds.map(function (row, index) {
    const taskId = row[0];
    if ((taskId === '' || taskId === null || taskId === undefined) &&
        sessionIds[index][0] !== '' && sessionIds[index][0] !== null) {
      changedRows.push(index);
      return [String(sessionIds[index][0])];
    }
    return [taskId];
  });
  writeChangedRowGroups_(sheet, 2, taskIdColumn, values, changedRows);
}

function writeSessionCalculatedFormulas_(sheet, firstRow, rowCount) {
  if (rowCount <= 0) {
    return;
  }
  writeSessionStatusFormulas_(sheet, firstRow, rowCount);
  const formulas = [];
  for (let row = firstRow; row < firstRow + rowCount; row += 1) {
    const sessionEnd = 'IF($E' + row + '="",NOW(),$E' + row + ')';
    const hasInterruptionOverride = '$U' + row + '<>""';
    const segmentIds = "'Session Segments'!$A$2:$A$5000";
    const segmentStarts = "'Session Segments'!$C$2:$C$5000";
    const rawSegmentEnds = "'Session Segments'!$D$2:$D$5000";
    const segmentEnds = 'IF(' + rawSegmentEnds + '="",NOW(),' + rawSegmentEnds + ')';
    const trackedMinutes =
      'SUMPRODUCT((' + segmentIds + '=$A' + row + ')*(' + segmentStarts + '<' +
      sessionEnd + ')*(' + segmentEnds + '>$D' + row + ')*' +
      '(IF(' + segmentEnds + '<' + sessionEnd + ',' + segmentEnds + ',' + sessionEnd + ')' +
      '-IF(' + segmentStarts + '>$D' + row + ',' + segmentStarts + ',$D' + row + '))*1440)';
    const otherActivityMinutes =
      'SUMPRODUCT((' + segmentIds + '<>"")*(' + segmentIds + '<>$A' + row + ')*(' +
      segmentStarts + '<' + sessionEnd + ')*(' + segmentEnds + '>$D' + row + ')*' +
      '(IF(' + segmentEnds + '<' + sessionEnd + ',' + segmentEnds + ',' + sessionEnd + ')' +
      '-IF(' + segmentStarts + '>$D' + row + ',' + segmentStarts + ',$D' + row + '))*1440)';
    formulas.push([
      '=IF(OR($A' + row + '="",$D' + row + '=""),"",MAX(0,(' +
        sessionEnd + '-$D' + row + ')*1440))',
      '=IF(OR($A' + row + '="",$D' + row + '=""),"",MAX(0,' +
        'IF(' + hasInterruptionOverride + ',MAX(0,$K' + row + '-$U' + row +
        '/60-$M' + row + '),' + trackedMinutes + ')))',
      '=IF(OR($A' + row + '="",$D' + row + '=""),"",MIN(MAX(0,$K' + row +
        '-$L' + row + '),IF(' + hasInterruptionOverride +
        ',MIN(MAX(0,$K' + row + '-$U' + row + '/60),MAX(0,' +
        otherActivityMinutes + ')),MAX(0,' + otherActivityMinutes + '))))',
      '=IF(OR($A' + row + '="",$D' + row + '=""),"",IF(' +
        hasInterruptionOverride + ',$U' + row + '/60,MAX(0,$K' + row +
        '-$L' + row + '-$M' + row + ')))',
      '=IF(OR($A' + row + '="",AND($H' + row + '="",$J' + row + '="")),"",' +
        '$L' + row + '-IF($J' + row + '<>"",$J' + row + '/60,N($H' + row + ')))'
    ]);
  }
  const formulaRange = sheet.getRange(firstRow, 11, rowCount, 5);
  const existingFormulas = typeof formulaRange.getFormulas === 'function'
    ? formulaRange.getFormulas()
    : null;
  const changedRows = formulas.reduce(function (changed, row, index) {
    if (!existingFormulas ||
        !existingFormulas[index] ||
        row.some(function (formula, column) {
          return existingFormulas[index][column] !== formula;
        })) {
      changed.push(index);
    }
    return changed;
  }, []);
  if (changedRows.length === 0) {
    return;
  }
  let groupStart = changedRows[0];
  let groupEnd = groupStart;
  for (let index = 1; index <= changedRows.length; index += 1) {
    const rowIndex = changedRows[index];
    if (rowIndex === groupEnd + 1) {
      groupEnd = rowIndex;
      continue;
    }
    const groupFormulas = formulas.slice(groupStart, groupEnd + 1);
    sheet.getRange(
      firstRow + groupStart,
      11,
      groupFormulas.length,
      5
    ).setFormulas(groupFormulas).setNumberFormat('0.00');
    groupStart = rowIndex;
    groupEnd = rowIndex;
  }
}

function writeSessionStatusFormulas_(sheet, firstRow, rowCount) {
  if (rowCount <= 0) {
    return;
  }

  const segmentIds = "'Session Segments'!$A$2:$A$5000";
  const segmentStarts = "'Session Segments'!$C$2:$C$5000";
  const segmentEnds = "'Session Segments'!$D$2:$D$5000";
  const formulas = [];
  for (let row = firstRow; row < firstRow + rowCount; row += 1) {
    const hasNoSegments = 'COUNTIF(' + segmentIds + ',$A' + row + ')=0';
    const latestSegmentIsOpen =
      'COUNTIFS(' + segmentIds + ',$A' + row + ',' + segmentStarts +
      ',MAXIFS(' + segmentStarts + ',' + segmentIds + ',$A' + row + '),' +
      segmentEnds + ',"")>0';
    formulas.push([
      '=IF($A' + row + '="","",IF($E' + row + '<>"","Completed",IF(' +
        hasNoSegments + ',IF($F' + row + '<>"","Paused","Active"),IF(' +
        latestSegmentIsOpen + ',"Active","Paused"))))'
    ]);
  }

  const statusColumn = SESSION_HEADERS.indexOf('Status') + 1;
  const statusRange = sheet.getRange(firstRow, statusColumn, rowCount, 1);
  const existingFormulas = statusRange.getFormulas();
  const changed = formulas.some(function (formulaRow, index) {
    return !existingFormulas[index] ||
      existingFormulas[index][0] !== formulaRow[0];
  });
  if (changed) {
    statusRange.setFormulas(formulas);
  }
}

function ensureTaskSummarySheet_(spreadsheet) {
  let sheet = spreadsheet.getSheetByName(TASK_SUMMARY_SHEET_NAME);
  const created = !sheet;
  if (!sheet) {
    sheet = spreadsheet.insertSheet(TASK_SUMMARY_SHEET_NAME);
  }

  const headerRange = sheet.getRange(1, 1, 1, TASK_SUMMARY_HEADERS.length);
  const existingHeaders = headerRange.getValues()[0];
  if (existingHeaders.every(function (header) {
    return header === '' || header === null;
  })) {
    if (sheet.getLastRow() > 1) {
      throw new Error('The Task Summary sheet contains data but has no headers.');
    }
    headerRange.setValues([TASK_SUMMARY_HEADERS])
      .setFontWeight('bold')
      .setBackground('#edf1f4');
    sheet.setColumnWidths(1, TASK_SUMMARY_HEADERS.length, 205);
  } else if (!TASK_SUMMARY_HEADERS.every(function (header, index) {
    return existingHeaders[index] === header;
  })) {
    throw new Error('The Task Summary sheet headers do not match the required schema.');
  }

  const taskIds = "'Sessions'!$P$2:$P$5000";
  const criteria = '$A$2:$A$5000';
  const estimatedSeconds = "'Sessions'!$J$2:$J$5000";
  const actualWorkMinutes = "'Sessions'!$L$2:$L$5000";
  const interruptionMinutes = "'Sessions'!$N$2:$N$5000";
  const totalElapsedMinutes = "'Sessions'!$K$2:$K$5000";
  const estimateDifferenceMinutes = "'Sessions'!$O$2:$O$5000";
  const estimatedWorkTotal =
    'SUMIF(' + taskIds + ',' + criteria + ',' + estimatedSeconds + ')';
  const formulas = [
    '=IFERROR(SORT(UNIQUE(FILTER(' + taskIds + ',' + taskIds + '<>""))),"")',
    '=ARRAYFORMULA(IF(' + criteria + '="","",IF(' + estimatedWorkTotal +
      '=0,"",' + estimatedWorkTotal + '/60)))',
    '=ARRAYFORMULA(IF(' + criteria + '="","",SUMIF(' + taskIds + ',' +
      criteria + ',' + actualWorkMinutes + ')))',
    '=ARRAYFORMULA(IF(' + criteria + '="","",SUMIF(' + taskIds + ',' +
      criteria + ',' + interruptionMinutes + ')))',
    '=ARRAYFORMULA(IF(' + criteria + '="","",SUMIF(' + taskIds + ',' +
      criteria + ',' + totalElapsedMinutes + ')))',
    '=ARRAYFORMULA(IF(' + criteria + '="","",IF(' + estimatedWorkTotal +
      '=0,"",SUMIF(' + taskIds + ',' + criteria + ',' +
      estimateDifferenceMinutes + '))))'
  ];
  const formulaRange = sheet.getRange(2, 1, 1, TASK_SUMMARY_HEADERS.length);
  const existingFormulas = formulaRange.getFormulas()[0];
  const formulasMatch = formulas.every(function (formula, index) {
    return existingFormulas[index] === formula;
  });
  if (!formulasMatch) {
    const existingValues = formulaRange.getValues()[0];
    const hasConflictingContent = existingFormulas.some(function (formula, index) {
      return formula !== '' || (existingValues[index] !== '' && existingValues[index] !== null);
    });
    if (hasConflictingContent) {
      throw new Error('The Task Summary formulas do not match the required schema.');
    }
    formulaRange.setFormulas([formulas]);
  }

  if (created) {
    sheet.getRange(2, 2, 4999, TASK_SUMMARY_HEADERS.length - 1)
      .setNumberFormat('0.00');
    sheet.getRange(2, TASK_SUMMARY_HEADERS.length, 4999, 1)
      .setNumberFormat('+0.00;-0.00;0.00');
  }
  return sheet;
}

function getOrCreateSleepSheet_(spreadsheet) {
  let sheet = spreadsheet.getSheetByName(SLEEP_SHEET_NAME);
  if (!sheet) {
    sheet = spreadsheet.insertSheet(SLEEP_SHEET_NAME);
    sheet.getRange(1, 1, 1, SLEEP_HEADERS.length).setValues([SLEEP_HEADERS]);
    sheet.setColumnWidths(1, SLEEP_HEADERS.length, 150);
    sheet.getRange('A:A').setNumberFormat('yyyy-mm-dd');
    sheet.getRange('B:C').setNumberFormat('yyyy-mm-dd h:mm AM/PM');
    sheet.getRange('D:D').setNumberFormat('0');
    sheet.getRange('E:E').setNumberFormat('0');
    sheet.getRange(1, 1, 1, SLEEP_HEADERS.length)
      .setFontWeight('bold')
      .setBackground('#edf1f4');
  }

  sheet.setFrozenRows(0);
  ensureSleepSheetHeaders_(sheet);
  return sheet;
}

function getSleepSheet_() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  const sheet = spreadsheet.getSheetByName(SLEEP_SHEET_NAME);
  if (!sheet) {
    throw new Error('The Sleep Log sheet was not found. Run setupSleepTracking_ from the Apps Script editor.');
  }
  ensureSleepSheetHeaders_(sheet);
  return sheet;
}

function ensureSleepSheetHeaders_(sheet) {
  const legacyHeaderCount = 5;
  const headers = sheet.getRange(1, 1, 1, SLEEP_HEADERS.length).getValues()[0];
  if (!SLEEP_HEADERS.slice(0, legacyHeaderCount)
    .every(function (header, index) { return headers[index] === header; })) {
    throw new Error('The Sleep Log headers do not match the required schema.');
  }

  let migrated = false;
  for (let index = legacyHeaderCount; index < SLEEP_HEADERS.length; index += 1) {
    if (headers[index] === SLEEP_HEADERS[index]) {
      continue;
    }
    if (headers[index] !== '' && headers[index] !== null) {
      throw new Error('The Sleep Log metadata columns do not match the required schema.');
    }
    if (sheet.getLastRow() > 1) {
      const metadataRows = sheet.getRange(
        2,
        index + 1,
        sheet.getLastRow() - 1,
        SLEEP_HEADERS.length - index
      ).getValues();
      if (metadataRows.some(function (row) {
        return row.some(function (value) { return value !== '' && value !== null; });
      })) {
        throw new Error('The Sleep Log metadata columns contain existing data and were left unchanged.');
      }
    }
    const newHeaders = SLEEP_HEADERS.slice(index);
    sheet.getRange(1, index + 1, 1, newHeaders.length)
      .setValues([newHeaders])
      .setFontWeight('bold')
      .setBackground('#edf1f4');
    newHeaders.forEach(function (header, offset) {
      sheet.setColumnWidth(index + offset + 1, header.length > 35 ? 230 : 190);
    });
    migrated = true;
    break;
  }
  if (migrated && sheet.getLastRow() > 1) {
    const sessionsSheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    backfillSessionSegments_(sessionsSheet, segmentsSheet);
    for (let row = 2; row <= sheet.getLastRow(); row += 1) {
      if (sheet.getRange(row, 1).getValue() !== '') {
        writeSleepAnalysisFormulas_(sheet, row);
      }
    }
  }
  const lastRow = sheet.getLastRow();
  if (lastRow > 1) {
    normalizeDateColumn_(sheet, 1, lastRow, 'sleep wake-up date', true);
    normalizeDateColumn_(sheet, 2, lastRow, 'sleep start time', false);
    normalizeDateColumn_(sheet, 3, lastRow, 'wake-up time', false);
    sheet.getRange('A:A').setNumberFormat('yyyy-mm-dd');
    sheet.getRange('B:C').setNumberFormat('yyyy-mm-dd h:mm AM/PM');
  }
  return sheet;
}

function readSleepRecords_() {
  const sheet = getSleepSheet_();
  const lastRow = sheet.getLastRow();
  if (lastRow < 2) {
    return [];
  }

  return sheet.getRange(2, 1, lastRow - 1, SLEEP_HEADERS.length).getValues()
    .filter(function (row) { return row[0] !== ''; })
    .map(function (row) {
      const wakeUpDate = row[0] instanceof Date
        ? Utilities.formatDate(row[0], TIME_ZONE, 'yyyy-MM-dd')
        : String(row[0]);
      return {
        wakeUpDate: wakeUpDate,
        sleepStartTime: row[1] instanceof Date
          ? Utilities.formatDate(row[1], TIME_ZONE, 'HH:mm')
          : '',
        wakeUpTime: row[2] instanceof Date
          ? Utilities.formatDate(row[2], TIME_ZONE, 'HH:mm')
          : '',
        durationMinutes: Number(row[3]) || 0,
        quality: row[4] === '' ? '' : String(row[4]),
        sessionId: row[5] === '' || row[5] === null ? null : String(row[5])
      };
    })
    .sort(function (a, b) { return b.wakeUpDate.localeCompare(a.wakeUpDate); });
}

function saveSleepRecord_(payload) {
  const record = validateSleepRecord_(payload);
  const lock = LockService.getScriptLock();
  lock.waitLock(10000);
  try {
    const sheet = getSleepSheet_();
    backfillSessionSegments_(getSessionsSheet_(), getSessionSegmentsSheet_());
    const lastRow = sheet.getLastRow();
    let matchingRow = 0;
    const sameDateRows = [];
    if (lastRow >= 2) {
      const values = sheet.getRange(2, 1, lastRow - 1, SLEEP_HEADERS.length).getValues();
      values.forEach(function (row, index) {
        const rowDate = row[0] instanceof Date
          ? Utilities.formatDate(row[0], TIME_ZONE, 'yyyy-MM-dd')
          : String(row[0]);
        const rowSessionId = row[5] === '' || row[5] === null ? '' : String(row[5]);
        if (record.sessionId && rowSessionId === record.sessionId) {
          if (matchingRow) {
            throw new Error('The Sleep Log contains duplicate entries for this sleep session.');
          }
          matchingRow = index + 2;
        } else if (rowDate === record.wakeUpDate) {
          const rowSleepStart = row[1] instanceof Date
            ? Utilities.formatDate(row[1], TIME_ZONE, 'HH:mm')
            : '';
          const rowWakeUp = row[2] instanceof Date
            ? Utilities.formatDate(row[2], TIME_ZONE, 'HH:mm')
            : '';
          const sameTimes = rowSleepStart === record.sleepStartTime &&
            rowWakeUp === record.wakeUpTime;
          if (sameTimes) {
            if (matchingRow) {
              throw new Error('The Sleep Log contains duplicate entries for this sleep record.');
            }
            matchingRow = index + 2;
          } else {
            sameDateRows.push(index + 2);
          }
        }
      });
    }
    if (!matchingRow && !record.sessionId && sameDateRows.length === 1) {
      matchingRow = sameDateRows[0];
    }

    const updated = Boolean(matchingRow);
    const targetRow = matchingRow || sheet.getLastRow() + 1;
    sheet.getRange(targetRow, 1, 1, 3).setValues([[
      record.wakeUpDateValue,
      record.sleepStart,
      record.wakeUp
    ]]);
    sheet.getRange(targetRow, 4)
      .setFormula('=(C' + targetRow + '-B' + targetRow + ')*1440')
      .setNumberFormat('0');
    sheet.getRange(targetRow, 5).setValue(record.quality);
    sheet.getRange(targetRow, 6).setValue(record.sessionId || '');
    writeSleepAnalysisFormulas_(sheet, targetRow);
    SpreadsheetApp.flush();
    return {
      wakeUpDate: record.wakeUpDate,
      sleepStartTime: Utilities.formatDate(record.sleepStart, TIME_ZONE, 'HH:mm'),
      wakeUpTime: Utilities.formatDate(record.wakeUp, TIME_ZONE, 'HH:mm'),
      durationMinutes: record.durationMinutes,
      quality: record.quality === '' ? '' : String(record.quality),
      sessionId: record.sessionId || null,
      updated: updated
    };
  } finally {
    lock.releaseLock();
  }
}

function validateSleepRecord_(payload) {
  if (!payload || typeof payload !== 'object') {
    throw new Error('Sleep details are required.');
  }
  if (typeof payload.wakeUpDate !== 'string' ||
      !/^\d{4}-\d{2}-\d{2}$/.test(payload.wakeUpDate)) {
    throw new Error('Choose a valid wake-up date.');
  }
  if (typeof payload.sleepStartTime !== 'string' ||
      !/^(?:[01]\d|2[0-3]):[0-5]\d$/.test(payload.sleepStartTime) ||
      typeof payload.wakeUpTime !== 'string' ||
      !/^(?:[01]\d|2[0-3]):[0-5]\d$/.test(payload.wakeUpTime)) {
    throw new Error('Enter valid sleep-start and wake-up times.');
  }

  const dateParts = payload.wakeUpDate.split('-').map(Number);
  const dateCheck = new Date(Date.UTC(dateParts[0], dateParts[1] - 1, dateParts[2]));
  if (dateCheck.getUTCFullYear() !== dateParts[0] ||
      dateCheck.getUTCMonth() !== dateParts[1] - 1 ||
      dateCheck.getUTCDate() !== dateParts[2]) {
    throw new Error('Choose a valid wake-up date.');
  }

  const wakeUp = Utilities.parseDate(
    payload.wakeUpDate + ' ' + payload.wakeUpTime,
    TIME_ZONE,
    'yyyy-MM-dd HH:mm'
  );
  let sleepStart = Utilities.parseDate(
    payload.wakeUpDate + ' ' + payload.sleepStartTime,
    TIME_ZONE,
    'yyyy-MM-dd HH:mm'
  );
  if (sleepStart.getTime() > wakeUp.getTime()) {
    sleepStart = new Date(sleepStart.getTime() - 24 * 60 * 60 * 1000);
  }
  const durationMinutes = Math.round((wakeUp.getTime() - sleepStart.getTime()) / 60000);
  if (durationMinutes <= 0 || durationMinutes > 24 * 60) {
    throw new Error('Sleep duration must be between 1 minute and 24 hours.');
  }

  let quality = '';
  if (payload.quality !== undefined && payload.quality !== '') {
    const qualityValue = Number(payload.quality);
    if (!Number.isInteger(qualityValue) || qualityValue < 1 || qualityValue > 5) {
      throw new Error('Sleep quality must be a rating from 1 to 5.');
    }
    quality = qualityValue;
  }

  const wakeUpDateValue = Utilities.parseDate(payload.wakeUpDate, TIME_ZONE, 'yyyy-MM-dd');
  const sessionId = payload.sessionId === undefined ||
      payload.sessionId === null ||
      payload.sessionId === ''
    ? ''
    : validateSessionId_(payload.sessionId);
  return {
    wakeUpDate: payload.wakeUpDate,
    wakeUpDateValue: wakeUpDateValue,
    sleepStart: sleepStart,
    wakeUp: wakeUp,
    durationMinutes: durationMinutes,
    quality: quality,
    sessionId: sessionId
  };
}

function writeSleepAnalysisFormulas_(sheet, row) {
  getSessionSegmentsSheet_();
  const segmentIds = "'Session Segments'!$A$2:$A$5000";
  const categories = "'Session Segments'!$B$2:$B$5000";
  const starts = "'Session Segments'!$C$2:$C$5000";
  const ends = 'IF(\'Session Segments\'!$D$2:$D$5000="",NOW(),\'Session Segments\'!$D$2:$D$5000)';
  const productive = '((' + categories + '="Business")+(' + categories + '="Studies"))';
  const wakeUp = '$C' + row;
  const routineEnd = 'IF(ISNUMBER($G' + row + '),$G' + row + ',MIN(NOW(),' + wakeUp + '+1))';
  const clippedEnd = 'IF(' + ends + '<' + routineEnd + ',' + ends + ',' + routineEnd + ')';
  const clippedStart = 'IF(' + starts + '>' + wakeUp + ',' + starts + ',' + wakeUp + ')';

  sheet.getRange(row, 7).setFormula(
    '=IFERROR(MIN(FILTER(IF(' + starts + '<' + wakeUp + ',' + wakeUp + ',' + starts + '),' +
    segmentIds + '<>"",' + productive + '>0,' + starts + '<' + wakeUp + '+1,' +
    ends + '>' + wakeUp + ')),"Waiting for your first activity")'
  ).setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  sheet.getRange(row, 8).setFormula(
    '=IF(ISNUMBER($G' + row + '),($G' + row + '-' + wakeUp + ')*1440,' +
    'MAX(0,(MIN(NOW(),' + wakeUp + '+1)-' + wakeUp + ')*1440))'
  ).setNumberFormat('0.00');
  sheet.getRange(row, 9).setFormula(
    '=IFERROR(SUMPRODUCT((' + segmentIds + '<>"")*(' + categories + '<>"Sleep")*(' +
    categories + '<>"Entertainment")*(' + starts + '<' + routineEnd + ')*(' +
    ends + '>' + wakeUp + ')*(' + clippedEnd + '-' + clippedStart + ')*1440),0)'
  ).setNumberFormat('0.00');
  sheet.getRange(row, 10).setFormula(
    '=IFERROR(SUMPRODUCT((' + segmentIds + '<>"")*(' + categories + '="Entertainment")*(' +
    starts + '<' + routineEnd + ')*(' + ends + '>' + wakeUp + ')*(' +
    clippedEnd + '-' + clippedStart + ')*1440),0)'
  ).setNumberFormat('0.00');

  const dayStart = '$A' + row;
  const dayEnd = dayStart + '+1';
  const dayClippedEnd = 'IF(' + ends + '<' + dayEnd + ',' + ends + ',' + dayEnd + ')';
  const dayClippedStart = 'IF(' + starts + '>' + dayStart + ',' + starts + ',' + dayStart + ')';
  sheet.getRange(row, 11).setFormula(
    '=IFERROR(SUMPRODUCT((' + segmentIds + '<>"")*' + productive + '*(' +
    starts + '<' + dayEnd + ')*(' + ends + '>' + dayStart + ')*(' +
    dayClippedEnd + '-' + dayClippedStart + ')*1440),0)'
  ).setNumberFormat('0.00');
}

function estimatedSecondsForRecord_(record) {
  if (record.estimatedDurationSeconds !== '' &&
      record.estimatedDurationSeconds !== null &&
      record.estimatedDurationSeconds !== undefined) {
    return Number(record.estimatedDurationSeconds);
  }
  if (record.estimatedDurationMinutes !== '' &&
      record.estimatedDurationMinutes !== null &&
      record.estimatedDurationMinutes !== undefined) {
    return Number(record.estimatedDurationMinutes) * 60;
  }
  return null;
}

function initialEstimateSecondsForPayload_(payload, currentEstimateSeconds) {
  if (payload.initialEstimatedDurationSeconds === undefined) {
    return currentEstimateSeconds;
  }
  const value = payload.initialEstimatedDurationSeconds;
  if (value === null || value === '') {
    return null;
  }
  const seconds = Number(value);
  if (!Number.isInteger(seconds) || seconds < 1 || seconds > 24 * 60 * 60) {
    throw new Error('Initial estimated duration must be from 1 second to 24 hours.');
  }
  return seconds;
}

function sleepRecordFromSession_(record) {
  if (String(record.category).toLowerCase() !== 'sleep' ||
      !record.endTime) {
    return null;
  }
  const sleepStart = toValidDate_(record.startTime, 'sleep start time');
  const wakeUp = toValidDate_(record.endTime, 'sleep wake-up time');
  const durationMinutes = (wakeUp.getTime() - sleepStart.getTime()) / 60000;
  if (durationMinutes <= 0 || durationMinutes > 24 * 60) {
    throw new Error('Sleep duration must be between 1 minute and 24 hours.');
  }
  const wakeUpDate = Utilities.formatDate(wakeUp, TIME_ZONE, 'yyyy-MM-dd');
  return {
    wakeUpDate: wakeUpDate,
    wakeUpDateValue: Utilities.parseDate(wakeUpDate, TIME_ZONE, 'yyyy-MM-dd'),
    sleepStart: sleepStart,
    wakeUp: wakeUp,
    durationMinutes: durationMinutes,
    quality: '',
    sessionId: validateSessionId_(record.id)
  };
}

function syncCompletedSleepRecord_(record) {
  const sleepRecord = sleepRecordFromSession_(record);
  if (!sleepRecord) {
    return;
  }
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  const sheet = getOrCreateSleepSheet_(spreadsheet);
  const lastRow = sheet.getLastRow();
  let targetRow = 0;
  let legacyMatchRow = 0;
  let legacyMatchQuality = '';

  if (lastRow >= 2) {
    const values = sheet.getRange(2, 1, lastRow - 1, SLEEP_HEADERS.length).getValues();
    values.forEach(function (row, index) {
      const rowSessionId = row[5] === '' || row[5] === null ? '' : String(row[5]);
      if (rowSessionId === sleepRecord.sessionId) {
        if (targetRow) {
          throw new Error('The Sleep Log contains duplicate entries for this sleep session.');
        }
        targetRow = index + 2;
        return;
      }
      if (!rowSessionId &&
          row[1] instanceof Date &&
          row[2] instanceof Date &&
          row[1].getTime() === sleepRecord.sleepStart.getTime() &&
          row[2].getTime() === sleepRecord.wakeUp.getTime()) {
        if (legacyMatchRow) {
          throw new Error('The Sleep Log contains duplicate entries for this sleep record.');
        }
        legacyMatchRow = index + 2;
        legacyMatchQuality = row[4] === '' ? '' : row[4];
      }
    });
  }

  if (!targetRow) {
    targetRow = legacyMatchRow || lastRow + 1;
  }
  const previousValues = targetRow <= lastRow
    ? sheet.getRange(targetRow, 1, 1, SLEEP_HEADERS.length).getValues()[0]
    : [];
  const quality = legacyMatchRow ? legacyMatchQuality : previousValues[4] || '';
  sheet.getRange(targetRow, 1, 1, 3).setValues([[
    sleepRecord.wakeUpDateValue,
    sleepRecord.sleepStart,
    sleepRecord.wakeUp
  ]]);
  sheet.getRange(targetRow, 4)
    .setFormula('=(C' + targetRow + '-B' + targetRow + ')*1440')
    .setNumberFormat('0');
  sheet.getRange(targetRow, 5).setValue(quality);
  sheet.getRange(targetRow, 6).setValue(sleepRecord.sessionId);
  writeSleepAnalysisFormulas_(sheet, targetRow);
  sheet.getRange(targetRow, 1).setNumberFormat('yyyy-mm-dd');
  sheet.getRange(targetRow, 2, 1, 2).setNumberFormat('yyyy-mm-dd h:mm AM/PM');
  SpreadsheetApp.flush();
}

function createDashboardSheet_() {
  getSessionsSheet_();
  getSessionSegmentsSheet_();
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  removeSpreadsheetCharts_(spreadsheet);
  spreadsheet.setRecalculationInterval(SpreadsheetApp.RecalculationInterval.MINUTE);
  let dashboard = spreadsheet.getSheetByName(DASHBOARD_SHEET_NAME);
  let categories = SESSION_CATEGORIES.slice();
  if (dashboard) {
    if (dashboard.getRange('A1').getDisplayValue().trim() !== 'Personal Time Tracker' ||
        dashboard.getRange('A11').getDisplayValue() !== 'Category') {
      throw new Error('The existing Dashboard does not match the generated layout. It was left unchanged.');
    }
    categories = readDashboardCategories_(dashboard);
    if (categories.length === 0) {
      categories = SESSION_CATEGORIES.slice();
    }

    dashboard.getRange('A44:H6000').breakApart();
    dashboard.getRange('I11:N6000').breakApart();
    dashboard.getRange('P11:U6000').breakApart();
    dashboard.getRange('A44:H6000').clearContent();
    dashboard.getRange('I11:N6000').clearContent();
    dashboard.getRange('P11:U6000').clearContent();
    dashboard.getRange('A44:H6000').clearFormat();
    dashboard.getRange('I11:N6000').clearFormat();
    dashboard.getRange('P11:U6000').clearFormat();
    dashboard.getRange('Z11:AF6000').clearContent();
    dashboard.getRange('Z11:AF6000').clearFormat();
    dashboard.getRange('A1:N10').breakApart();
  } else {
    dashboard = spreadsheet.insertSheet(DASHBOARD_SHEET_NAME);
    dashboard.insertRowsAfter(dashboard.getMaxRows(), 5000);
  }
  if (categories.length > CATEGORY_CAPACITY) {
    throw new Error('The Dashboard supports up to ' + CATEGORY_CAPACITY + ' categories.');
  }

  dashboard.setTabColor('#34495e');
  dashboard.setFrozenRows(0);
  dashboard.setColumnWidths(1, 14, 80);
  dashboard.setColumnWidth(1, 95);
  dashboard.setColumnWidth(2, 100);
  dashboard.setColumnWidth(3, 165);
  dashboard.setColumnWidths(4, 5, 85);
  dashboard.setColumnWidth(9, 95);
  dashboard.setColumnWidth(10, 100);
  dashboard.setColumnWidth(11, 165);
  dashboard.setColumnWidth(12, 85);
  dashboard.setColumnWidth(13, 85);
  dashboard.setColumnWidth(14, 85);
  dashboard.setColumnWidth(16, 95);
  dashboard.setColumnWidth(17, 100);
  dashboard.setColumnWidth(18, 165);
  dashboard.setColumnWidths(19, 3, 85);
  dashboard.setColumnWidths(24, 2, 90);
  dashboard.setColumnWidths(39, 8, 110);

  dashboard.getRange('A1:L1').merge()
    .setValue('Personal Time Tracker')
    .setFontSize(20)
    .setFontWeight('bold')
    .setFontColor('#17212b');
  dashboard.getRange('A2:L2').merge()
    .setValue('Live dashboard powered by your Sessions sheet')
    .setFontColor('#66717c');
  dashboard.getRange('A4:H4').setValues([[
    'Period', 'Today', '', 'From', new Date(Date.now() - 6 * 24 * 60 * 60 * 1000), '', 'To', new Date()
  ]]);
  dashboard.getRange('B4').setDataValidation(
    SpreadsheetApp.newDataValidation()
      .requireValueInList([
        'Today', 'Yesterday', 'This Week', 'This Month',
        'Last Week', 'Last Month', 'Custom Date Range'
      ], true)
      .setAllowInvalid(false)
      .build()
  );
  const dateValidation = SpreadsheetApp.newDataValidation()
    .requireDate()
    .setAllowInvalid(false)
    .build();
  dashboard.getRange('E4').setDataValidation(dateValidation).setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  dashboard.getRange('H4').setDataValidation(dateValidation).setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  dashboard.getRange('A5').setValue('Range starts');
  dashboard.getRange('B5').setFormula(
    '=IF($B$4="Custom Date Range",IF(AND(ISNUMBER($E$4),ISNUMBER($H$4),$E$4<=$H$4),$E$4,""),IF($B$4="Yesterday",TODAY()-1,IF($B$4="This Week",TODAY()-WEEKDAY(TODAY(),2)+1,IF($B$4="This Month",EOMONTH(TODAY(),-1)+1,IF($B$4="Last Week",TODAY()-WEEKDAY(TODAY(),2)-6,IF($B$4="Last Month",EOMONTH(TODAY(),-2)+1,TODAY()))))))'
  ).setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  dashboard.getRange('C5').setValue('Range ends');
  dashboard.getRange('D5').setFormula(
    '=IF($B$4="Custom Date Range",IF(AND(ISNUMBER($E$4),ISNUMBER($H$4),$E$4<=$H$4),$H$4+1/86400,""),IF(OR($B$4="This Week",$B$4="This Month"),TODAY()+1,IF($B$4="Yesterday",TODAY(),IF($B$4="Last Week",TODAY()-WEEKDAY(TODAY(),2)+1,IF($B$4="Last Month",EOMONTH(TODAY(),-1)+1,TODAY()+1)))))'
  ).setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  dashboard.getRange('E5:L5').merge().setFormula(
    '=IF($B$4<>"Custom Date Range","",IF(OR(NOT(ISNUMBER($E$4)),NOT(ISNUMBER($H$4))),"Choose both custom date and time values",IF($E$4>$H$4,"From date/time must be on or before To date/time",IF(INT($H$4)-INT($E$4)+1>366,"Daily chart shows the first 366 days; summary totals cover the full range",""))))'
  ).setFontColor('#9a5b00');

  dashboard.getRange('A7:B7').merge();
  dashboard.getRange('C7:D7').merge();
  dashboard.getRange('E7:F7').merge();
  dashboard.getRange('G7:H7').merge();
  dashboard.getRange('A8:B9').merge();
  dashboard.getRange('C8:D9').merge();
  dashboard.getRange('E8:F9').merge();
  dashboard.getRange('G8:H9').merge();
  updateDashboardSummary_(dashboard);
  dashboard.getRange('A7:H7')
    .setBackground('#edf1f4')
    .setFontColor('#56616b')
    .setFontWeight('bold')
    .setFontSize(9);
  dashboard.getRange('A8:H9')
    .setBackground('#f7f9fa')
    .setFontColor('#17212b')
    .setFontSize(18)
    .setFontWeight('bold')
    .setHorizontalAlignment('center')
    .setVerticalAlignment('middle');

  dashboard.getRange('I7:N7').merge()
    .setValue('ACTIVE SESSION')
    .setBackground('#edf1f4')
    .setFontColor('#56616b')
    .setFontWeight('bold')
    .setFontSize(9);
  dashboard.getRange('I8:N9').merge()
    .setFormula(
      '=IF(COUNTIFS(\'Session Segments\'!$A$2:$A$5000,"<>",' +
      '\'Session Segments\'!$D$2:$D$5000,"")=0,' +
      '"No active session",' + buildActiveSessionDurationFormula_() + ')'
    )
    .setNumberFormat('[h]:mm:ss')
    .setBackground('#f7f9fa')
    .setFontColor('#17212b')
    .setFontSize(18)
    .setFontWeight('bold')
    .setHorizontalAlignment('center');

  dashboard.getRange('A10:B10').merge()
    .clearContent();
  dashboard.getRange('A11:B11').setValues([['Category', 'Tracked time']]);
  const categoryValues = categories.map(function (category) {
    return [category];
  });
  while (categoryValues.length < CATEGORY_CAPACITY) {
    categoryValues.push(['']);
  }
  dashboard.getRange(CATEGORY_START_ROW, 1, CATEGORY_CAPACITY, 2).clearContent();
  dashboard.getRange(CATEGORY_START_ROW, 1, CATEGORY_CAPACITY, 1).setValues(categoryValues);
  for (let index = 0; index < CATEGORY_CAPACITY; index += 1) {
    const row = index + CATEGORY_START_ROW;
    dashboard.getRange(row, 2).setFormula(
      '=IF($A' + row + '="","",IF(NOT(ISNUMBER($B$5)),"",(' +
      buildTrackedHoursExpression_('$B$5', '$D$5', '$A' + row) + ')/24))'
    ).setNumberFormat('[h]:mm:ss');
  }
  dashboard.getRange('A11:B11')
    .setBackground('#edf1f4')
    .setFontWeight('bold');

  dashboard.getRange('X11:Y11').setValues([['Day', 'Tracked time (hours)']]);
  const dailyRows = 366;
  for (let index = 0; index < dailyRows; index += 1) {
    const row = index + 12;
    dashboard.getRange(row, 24).setFormula(
      '=IF(OR(NOT(ISNUMBER($B$5)),NOT(ISNUMBER($D$5)),ROW()-12>INT($D$5-1/86400)-INT($B$5)),"",INT($B$5)+ROW()-12)'
    ).setNumberFormat('mmm d, yyyy');
    dashboard.getRange(row, 25).setFormula(
      '=IF($X' + row + '="","",' +
      buildTrackedHoursExpression_('MAX($X' + row + ',$B$5)', 'MIN($X' + row + '+1,$D$5)') + ')'
    ).setNumberFormat('0.00 "h"');
  }
  dashboard.getRange('X11:Y11')
    .setBackground('#edf1f4')
    .setFontWeight('bold');
  dashboard.getRange('AF10').clearContent();
  initializeDashboardSleepSection_(dashboard);
  initializeDashboardProductivitySection_(dashboard);
  clearLegacyDashboardAnalytics_(dashboard);

  dashboard.showColumns(16, 6);
  dashboard.getRange('I11:N11').merge().setValue('Activity timeline (selected range)');
  dashboard.getRange('I12:M12').setValues([[
    'Start time', 'End time', 'Activity', 'Category', 'Duration'
  ]]);
  dashboard.getRange('I13').setFormula(buildSegmentTimelineFormula_('$B$5', '$D$5', true));
  dashboard.getRange('P11:U11').merge().setValue('Recent sessions (latest 10)');
  dashboard.getRange('P12:T12').setValues([[
    'Start time', 'End time', 'Activity', 'Category', 'Duration'
  ]]);
  dashboard.getRange('P13').setFormula(buildSegmentTimelineFormula_(null, null, false));
  dashboard.getRange('I11:N12')
    .setBackground('#edf1f4')
    .setFontWeight('bold');
  dashboard.getRange('P11:U12')
    .setBackground('#edf1f4')
    .setFontWeight('bold');
  dashboard.getRange('I13:J6000').setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  dashboard.getRange('M13:M6000').setNumberFormat('[h]:mm:ss');
  dashboard.getRange('P13:Q6000').setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  dashboard.getRange('T13:T6000').setNumberFormat('[h]:mm:ss');
  dashboard.getRange('I12:N6000').setWrap(true);
  dashboard.getRange('P12:U6000').setWrap(true);

  dashboard.hideColumns(24, 15);
  dashboard.getRange('A1:U1000').setFontFamily('Arial');
  dashboard.getRange('A1:U1000').setVerticalAlignment('middle');
  dashboard.setActiveRange(dashboard.getRange('A1'));
  dashboard.activate();
  SpreadsheetApp.flush();
  return 'Dashboard created or refreshed in the Personal Time Tracker spreadsheet.';
}

function removeSpreadsheetCharts_(spreadsheet) {
  const targetSpreadsheet = spreadsheet || SpreadsheetApp.openById(SPREADSHEET_ID);
  let removedChartCount = 0;
  targetSpreadsheet.getSheets().forEach(function (sheet) {
    sheet.getCharts().forEach(function (chart) {
      sheet.removeChart(chart);
      removedChartCount += 1;
    });
  });
  return removedChartCount;
}

function applySpreadsheetMaintenance() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  const removedChartCount = removeSpreadsheetCharts_(spreadsheet);
  const dashboard = spreadsheet.getSheetByName(DASHBOARD_SHEET_NAME);
  if (!dashboard) {
    throw new Error('The Dashboard sheet was not found.');
  }
  initializeDashboardSleepSection_(dashboard);
  initializeDashboardProductivitySection_(dashboard);
  clearLegacyDashboardAnalytics_(dashboard);
  SpreadsheetApp.flush();
  return {
    removedChartCount: removedChartCount,
    productivityLayout: dashboard.getRange('AL10').getValue()
  };
}

function updateDashboardSummary_(dashboard) {
  dashboard.getRange('A10:B10').clearContent();
  dashboard.getRange('C4').setFormula(
    '=IF(OR($B$4="Today",$B$4="Yesterday"),"(24 hours)",' +
    'IF(OR($B$4="This Week",$B$4="Last Week"),"(168 hours)",' +
    'IF($B$4="This Month","("&(DAY(EOMONTH(TODAY(),0))*24)&" hours)",' +
    'IF($B$4="Last Month","("&(DAY(EOMONTH(TODAY(),-1))*24)&" hours)",' +
    'IF(AND($B$4="Custom Date Range",ISNUMBER($E$4),ISNUMBER($H$4),$E$4<=$H$4),' +
    '"("&((INT($H$4)-INT($E$4)+1)*24)&" hours)","")))))'
  ).setFontColor('#66717c').setFontSize(9);
  dashboard.getRange('A7:B7').setValue('TRACKED IN RANGE');
  dashboard.getRange('C7:D7').setValue('PRODUCTIVE IN RANGE');
  dashboard.getRange('E7:F7').setValue('SESSIONS IN RANGE');
  dashboard.getRange('G7:H7').setValue('AVERAGE SESSION');
  dashboard.getRange('A8:B9').setFormula(
    buildTrackedDurationFormula_('$B$5', '$D$5')
  );
  const productiveTimeFormula = PRODUCTIVE_CATEGORIES.map(function (category) {
    return 'SUMIF($A$12:$A$43,"' + category.replace(/"/g, '""') + '",$B$12:$B$43)';
  }).join('+');
  dashboard.getRange('C8:D9').setFormula(
    '=IF(NOT(ISNUMBER($B$5)),"",' + productiveTimeFormula + ')'
  );
  dashboard.getRange('E8:F9').setFormula(buildSessionCountFormula_('$B$5', '$D$5'));
  dashboard.getRange('G8:H9').setFormula(
    '=IF(OR(NOT(ISNUMBER($B$5)),$E$8=0),"",$A$8/$E$8)'
  );
  dashboard.getRange('A8:D9').setNumberFormat('[h]:mm:ss');
  dashboard.getRange('E8:F9').setNumberFormat('0');
  dashboard.getRange('G8:H9').setNumberFormat('[h]:mm:ss');
}

function initializeDashboardSleepSection_(dashboard) {
  const marker = dashboard.getRange('AF10');
  if (marker.getValue() === 'sleep-productivity-v3') {
    return;
  }
  const analyticsValues = dashboard.getRange('Q1:W10').getValues();
  const analyticsAreaHasValues = analyticsValues.some(function (row) {
    return row.some(function (value) { return value !== '' && value !== null; });
  });
  if (analyticsAreaHasValues &&
      dashboard.getRange('Q1').getValue() !== 'Sleep & productivity (selected period)') {
    throw new Error('The Dashboard Q1 analytics area contains existing data and was left unchanged.');
  }
  const sleepDateRange = "'Sleep Log'!$A$2:$A$5000";
  const sleepMinutesRange = "'Sleep Log'!$D$2:$D$5000";
  const selectedSleepFilter = sleepDateRange + '>=$B$5,' +
    sleepDateRange + '<$D$5';
  const selectedSleepDayCount =
    'COUNTUNIQUE(FILTER(' + sleepDateRange + ',' + selectedSleepFilter + '))';
  const selectedSleepHours =
    'FILTER(' + sleepMinutesRange + '/60,' + selectedSleepFilter + ')';
  dashboard.getRange('Q1:W10').breakApart();
  dashboard.getRange('Q1:W10').clearContent().clearFormat();

  dashboard.getRange('Q1:W1').merge()
    .setValue('Sleep & productivity (selected period)')
    .setBackground('#edf1f4')
    .setFontColor('#56616b')
    .setFontWeight('bold');
  dashboard.getRange('Q2:R2').merge().setValue('Average sleep');
  dashboard.getRange('S2:T2').merge().setValue('Longest sleep');
  dashboard.getRange('U2:W2').merge().setValue('Shortest sleep');
  dashboard.getRange('Q3:R3').merge()
    .setFormula('=IFERROR(AVERAGE(' + selectedSleepHours + '),"")')
    .setNumberFormat('0.00 "h"');
  dashboard.getRange('S3:T3').merge()
    .setFormula('=IFERROR(IF(' + selectedSleepDayCount + '<2,"",MAX(' +
      selectedSleepHours + ')),"")')
    .setNumberFormat('0.00 "h"');
  dashboard.getRange('U3:W3').merge()
    .setFormula('=IFERROR(IF(' + selectedSleepDayCount + '<2,"",MIN(' +
      selectedSleepHours + ')),"")')
    .setNumberFormat('0.00 "h"');
  dashboard.getRange('Q4:R4').merge().setValue('Average productive time');
  dashboard.getRange('S4:T4').merge().setValue('Days with sleep');
  dashboard.getRange('U4:W4').merge().setValue('Average untracked time');
  dashboard.getRange('Q5:R5').merge()
    .setFormula('=IFERROR(AVERAGE($AA$12:$AA$377),"")')
    .setNumberFormat('0.00 "h"');
  dashboard.getRange('S5:T5').merge()
    .setFormula('=IFERROR(' + selectedSleepDayCount + ',0)')
    .setNumberFormat('0');
  dashboard.getRange('U5:W5').merge()
    .setFormula(
      '=IFERROR(AVERAGE(FILTER($AK$12:$AK$377,$X$12:$X$377>=$B$5,' +
      '$X$12:$X$377<$D$5,(($AJ$12:$AJ$377>0)+($Z$12:$Z$377>0))>0)),"")'
    )
    .setNumberFormat('0.00 "h"');
  dashboard.getRange('Q6:W6').merge()
    .setValue('Custom ranges: untracked average covers the first 366 days.')
    .setFontColor('#66717c')
    .setFontSize(8);
  dashboard.getRange('Q2:W2')
    .setBackground('#edf1f4')
    .setFontWeight('bold')
    .setHorizontalAlignment('center');
  dashboard.getRange('Q4:W4')
    .setBackground('#edf1f4')
    .setFontWeight('bold')
    .setHorizontalAlignment('center');
  dashboard.getRange('Q3:W3')
    .setBackground('#f7f9fa')
    .setFontSize(15)
    .setFontWeight('bold')
    .setHorizontalAlignment('center');
  dashboard.getRange('Q5:W5')
    .setBackground('#f7f9fa')
    .setFontSize(15)
    .setFontWeight('bold')
    .setHorizontalAlignment('center');

  dashboard.getRange('Q7:S7').merge().setValue('Sleep duration range');
  dashboard.getRange('T7:V7').merge().setValue('Avg. productive time (hours)');
  dashboard.getRange('W7').setValue('Days');
  dashboard.getRange('Q8:S10').breakApart();
  dashboard.getRange('T8:V10').breakApart();
  dashboard.getRange('Q8:Q10').setValues([
    ['Less than 6 hours'],
    ['6–8 hours'],
    ['More than 8 hours']
  ]);
  for (let groupIndex = 0; groupIndex < 3; groupIndex += 1) {
    const row = groupIndex + 8;
    dashboard.getRange('Q' + row + ':S' + row).merge();
    dashboard.getRange('T' + row + ':V' + row).merge().setFormula(
      '=IFERROR(AVERAGEIF($AB$12:$AB$377,$Q' + row + ',$AA$12:$AA$377),"")'
    ).setNumberFormat('0.00');
    dashboard.getRange('W' + row).setFormula(
      '=COUNTIF($AB$12:$AB$377,$Q' + row + ')'
    ).setNumberFormat('0');
  }
  dashboard.getRange('Q7:W7')
    .setBackground('#edf1f4')
    .setFontWeight('bold');
  dashboard.getRange('Q7:W10').setWrap(true);

  dashboard.getRange('Z11:AB11').setValues([[
    'Sleep (hours)', 'Productive time (hours)', 'Sleep range'
  ]]);
  dashboard.getRange('AD11:AE14').setValues([
    ['Sleep duration range', 'Avg. productive time (hours)'],
    ['Less than 6 hours', ''],
    ['6–8 hours', ''],
    ['More than 8 hours', '']
  ]);
  for (let groupIndex = 0; groupIndex < 3; groupIndex += 1) {
    const row = groupIndex + 12;
    dashboard.getRange(row, 31).setFormula(
      '=IFERROR(AVERAGEIF($AB$12:$AB$377,$AD' + row + ',$AA$12:$AA$377),"")'
    ).setNumberFormat('0.00');
  }
  dashboard.getRange('AD11:AE11')
    .setBackground('#edf1f4')
    .setFontWeight('bold');

  const firstDailyRow = 12;
  const lastDailyRow = 377;
  const sleepHoursFormulas = [];
  const productiveHoursFormulas = [];
  const sleepRangeFormulas = [];
  for (let row = firstDailyRow; row <= lastDailyRow; row += 1) {
    const dateCell = '$X' + row;
    sleepHoursFormulas.push([
      '=IF(OR(' + dateCell + '="",COUNTIF(' + sleepDateRange + ',' + dateCell +
      ')=0),"",SUMIF(' + sleepDateRange + ',' + dateCell + ',' + sleepMinutesRange + ')/60)'
    ]);

    const productiveHoursExpression = PRODUCTIVE_CATEGORIES.map(function (category) {
      return buildTrackedHoursExpression_(
        'MAX(' + dateCell + ',$B$5)',
        'MIN(' + dateCell + '+1,$D$5)',
        '"' + category.replace(/"/g, '""') + '"'
      );
    }).join('+');
    productiveHoursFormulas.push([
      '=IF(OR(' + dateCell + '="",COUNTIF(' + sleepDateRange + ',' + dateCell +
      ')=0),"",(' + productiveHoursExpression + '))'
    ]);
    sleepRangeFormulas.push([
      '=IF($Z' + row + '="","",IF($Z' + row +
      '<6,"Less than 6 hours",IF($Z' + row + '<=8,"6–8 hours","More than 8 hours")))'
    ]);
  }
  const dailyRowCount = lastDailyRow - firstDailyRow + 1;
  dashboard.getRange(firstDailyRow, 26, dailyRowCount, 1)
    .setFormulas(sleepHoursFormulas)
    .setNumberFormat('0.00');
  dashboard.getRange(firstDailyRow, 27, dailyRowCount, 1)
    .setFormulas(productiveHoursFormulas)
    .setNumberFormat('0.00');
  dashboard.getRange(firstDailyRow, 28, dailyRowCount, 1)
    .setFormulas(sleepRangeFormulas);
  dashboard.getRange('Z11:AB11')
    .setBackground('#edf1f4')
    .setFontWeight('bold');
  dashboard.hideColumns(24, 15);

  dashboard.getRange('AF10').setValue('sleep-productivity-v3');
}

function clearLegacyDashboardAnalytics_(dashboard) {
  const sleepMarker = dashboard.getRange('AF10').getValue();
  const sleepTitle = dashboard.getRange('A45').getValue();
  if (['sleep-productivity-v1', 'sleep-productivity-v2', 'sleep-productivity-v3'].indexOf(sleepMarker) !== -1 &&
      sleepTitle === 'Sleep & productivity (selected period)') {
    dashboard.getRange('A45:H45').breakApart();
    dashboard.getRange('A45:H53').clearContent().clearFormat();
  }
  const oldAnalyticsTitle = dashboard.getRange('AM45').getValue();
  if (['sleep-productivity-v2', 'sleep-productivity-v3'].indexOf(sleepMarker) !== -1 &&
      oldAnalyticsTitle === 'Sleep & productivity (selected period)') {
    dashboard.getRange('AM45:AT45').breakApart();
    dashboard.getRange('AM45:AT53').clearContent().clearFormat();
  }

  const productivityTitle = dashboard.getRange('A55').getValue();
  const morningRoutineTitle = dashboard.getRange('A65').getValue();
  const productivityMarker = dashboard.getRange('AL10').getValue();
  const knownProductivityMarkers = [
    'productivity-analytics-v1',
    'productivity-analytics-v2',
    'productivity-analytics-v3',
    'productivity-analytics-v4',
    'productivity-analytics-v5',
    'productivity-analytics-v6',
    'productivity-analytics-v7',
    'productivity-analytics-v8',
    'productivity-analytics-v9'
  ];
  if (knownProductivityMarkers.indexOf(productivityMarker) !== -1 &&
      productivityTitle === 'Productivity classification (selected period)' &&
      morningRoutineTitle === 'Morning routine analysis (selected period)') {
    dashboard.getRange('A55:H55').breakApart();
    dashboard.getRange('A65:H65').breakApart();
    dashboard.getRange('A55:H6000').clearContent().clearFormat();
  }
}

function ensureDashboardAnalyticsLayout_(dashboard) {
  if (dashboard.getRange('AF10').getValue() !== 'sleep-productivity-v3' ||
      dashboard.getRange('AL10').getValue() !== 'productivity-analytics-v9') {
    initializeDashboardSleepSection_(dashboard);
    initializeDashboardProductivitySection_(dashboard);
  }
  clearLegacyDashboardAnalytics_(dashboard);
}

function initializeDashboardProductivitySection_(dashboard) {
  const marker = 'productivity-analytics-v9';
  const markerCell = dashboard.getRange('AL10');
  const existingMarker = markerCell.getValue();
  const summaryValues = dashboard.getRange('AM1:AT6').getValues();
  const summaryHasValues = summaryValues.some(function (row) {
    return row.some(function (value) { return value !== '' && value !== null; });
  });
  const summaryIsExpected =
    dashboard.getRange('AM1').getValue() === 'Productivity classification (selected period)';
  const knownPreviousMarker = [
    'productivity-analytics-v1',
    'productivity-analytics-v2',
    'productivity-analytics-v3',
    'productivity-analytics-v4',
    'productivity-analytics-v5',
    'productivity-analytics-v6',
    'productivity-analytics-v7',
    'productivity-analytics-v8'
  ].indexOf(existingMarker) !== -1;
  const oldSectionValues = dashboard.getRange('A75:H87').getValues();
  const oldSectionHasValues = oldSectionValues.some(function (row) {
    return row.some(function (value) { return value !== '' && value !== null; });
  });
  const compactSectionValues = dashboard.getRange('A55:H67').getValues();
  const compactSectionIsExpected =
    compactSectionValues[0][0] === 'Productivity classification (selected period)' &&
    compactSectionValues[10][0] === 'Morning routine analysis (selected period)';
  const currentSectionCanMove =
    ['productivity-analytics-v5', 'productivity-analytics-v6'].indexOf(existingMarker) !== -1 &&
    compactSectionIsExpected;
  const oldSectionIsExpected =
    oldSectionValues[0][0] === 'Productivity classification (selected period)' &&
    oldSectionValues[10][0] === 'Morning routine analysis (selected period)';
  const compactSectionHasValues = compactSectionValues.some(function (row) {
    return row.some(function (value) { return value !== '' && value !== null; });
  });
  const analyticsSectionValues = dashboard.getRange('AM55:AT6000').getValues();
  const analyticsSectionHasValues = analyticsSectionValues.some(function (row) {
    return row.some(function (value) { return value !== '' && value !== null; });
  });
  const analyticsSectionIsExpected =
    dashboard.getRange('AM55').getValue() === 'Productivity classification (selected period)' &&
    dashboard.getRange('AM65').getValue() === 'Morning routine analysis (selected period)';
  if (existingMarker !== marker) {
    const reservedValues = dashboard.getRange('AG10:AL377').getValues();
    const hiddenHasValues = reservedValues.some(function (row) {
      return row.some(function (value) { return value !== '' && value !== null; });
    });
    const unsafePreviousSection =
      knownPreviousMarker && oldSectionHasValues && !oldSectionIsExpected;
    const unexpectedVisibleData = !knownPreviousMarker && oldSectionHasValues;
    if ((summaryHasValues && !summaryIsExpected) ||
        (compactSectionHasValues && !currentSectionCanMove) || unsafePreviousSection ||
        (analyticsSectionHasValues && !analyticsSectionIsExpected) ||
        (!knownPreviousMarker && (hiddenHasValues || unexpectedVisibleData))) {
      throw new Error('The Dashboard analytics columns contain existing data and were left unchanged.');
    }
  }

  dashboard.getRange('AM1:AT6').breakApart();
  dashboard.getRange('AM1:AT6').clearContent().clearFormat();
  dashboard.getRange('AM55:AT6000').breakApart();
  dashboard.getRange('AM55:AT6000').clearContent().clearFormat();

  if (knownPreviousMarker) {
    dashboard.getRange('A75:H75').breakApart();
    dashboard.getRange('A81:H81').breakApart();
    dashboard.getRange('A85:F85').breakApart();
    dashboard.getRange('A75:H81').clearContent().clearFormat();
    dashboard.getRange('A85:F86').clearContent().clearFormat();
    dashboard.getRange('A87').clearContent();
    dashboard.getRange('AK75').clearContent();
  }

  const helperHeaders = [
    'Productive hours',
    'Unproductive hours',
    'Personal hours',
    'Total classified hours',
    'Untracked hours'
  ];
  const existingHeaders = dashboard.getRange('AG11:AK11').getValues()[0];
  if (existingMarker === marker &&
      !helperHeaders.every(function (header, index) {
        return existingHeaders[index] === header;
      })) {
    throw new Error('The Dashboard productivity analytics schema does not match.');
  }
  dashboard.getRange('AG11:AK11').setValues([helperHeaders]);
  const dailyRows = 366;
  const dailyFormulas = [];
  const personalCategories = getPersonalCategories_().filter(function (category) {
    const normalized = category.toLowerCase();
    return PRODUCTIVE_CATEGORIES.concat(UNPRODUCTIVE_CATEGORIES)
      .map(function (item) { return item.toLowerCase(); })
      .indexOf(normalized) === -1 && normalized !== 'sleep';
  });
  const productiveExpression = buildCategoryHoursExpression_(
    PRODUCTIVE_CATEGORIES,
    '$X{row}',
    '$X{row}+1'
  );
  const unproductiveExpression = buildCategoryHoursExpression_(
    UNPRODUCTIVE_CATEGORIES,
    '$X{row}',
    '$X{row}+1'
  );
  const personalExpression = buildCategoryHoursExpression_(
    personalCategories,
    '$X{row}',
    '$X{row}+1'
  );
  for (let index = 0; index < dailyRows; index += 1) {
    const row = index + 12;
    const availableHours = 'MAX(0,(MIN($D$5,NOW(),$X' + row + '+1)-MAX($B$5,$X' + row + '))*24)';
    dailyFormulas.push([
      '=IF($X' + row + '="","",' + productiveExpression.replace(/\{row\}/g, row) + ')',
      '=IF($X' + row + '="","",' + unproductiveExpression.replace(/\{row\}/g, row) + ')',
      '=IF($X' + row + '="","",' + personalExpression.replace(/\{row\}/g, row) + ')',
      '=IF($X' + row + '="","",SUM(AG' + row + ':AI' + row + '))',
      '=IF($X' + row + '="","",MAX(0,' + availableHours + '-N($Z' + row + ')-$AJ' + row + '))'
    ]);
  }
  dashboard.getRange(12, 33, dailyRows, 5).setFormulas(dailyFormulas);
  dashboard.getRange('AG11:AK11').setBackground('#edf1f4').setFontWeight('bold');
  dashboard.getRange('AG12:AK377').setNumberFormat('0.000');

  const segmentStart = "'Session Segments'!$C$2:$C$5000";
  const segmentEnd = 'IF(\'Session Segments\'!$D$2:$D$5000="",NOW(),\'Session Segments\'!$D$2:$D$5000)';
  const sleepStart = "'Sleep Log'!$B$2:$B$5000";
  const sleepEnd = "'Sleep Log'!$C$2:$C$5000";
  const rangeEnd = 'MIN($D$5,NOW())';
  const sleepOverlap = 'SUMPRODUCT((' + sleepStart + '<>"")*(' + sleepStart + '<' + rangeEnd +
    ')*(' + sleepEnd + '>$B$5)*(IF(' + sleepEnd + '<' + rangeEnd + ',' + sleepEnd + ',' +
    rangeEnd + ')-IF(' + sleepStart + '>$B$5,' + sleepStart + ',' + '$B$5))*24)';
  const wakingHours = 'MAX(0,(' + rangeEnd + '-$B$5)*24-' + sleepOverlap + ')';

  dashboard.getRange('AM1:AT1').merge()
    .setValue('Productivity classification (selected period)')
    .setBackground('#edf1f4')
    .setFontWeight('bold');
  dashboard.getRange('AM2:AP2').setValues([[
    'Classification', 'Total time', '% of waking time', 'Average per day'
  ]]).setBackground('#edf1f4').setFontWeight('bold');
  dashboard.getRange('AM3:AM5').setValues([
    ['Productive'],
    ['Unproductive'],
    ['Personal']
  ]);
  dashboard.getRange('AK55').setFormula(
    '=IF(OR(NOT(ISNUMBER($B$5)),NOT(ISNUMBER($D$5))),"",'+ wakingHours + ')'
  ).setNumberFormat('0.00');
  const classes = [
    { row: 3, helperColumn: 'AG' },
    { row: 4, helperColumn: 'AH' },
    { row: 5, helperColumn: 'AI' }
  ];
  classes.forEach(function (item) {
    const classTotals = item.row === 3
      ? buildCategoryHoursExpression_(PRODUCTIVE_CATEGORIES, '$B$5', '$D$5')
      : item.row === 4
        ? buildCategoryHoursExpression_(UNPRODUCTIVE_CATEGORIES, '$B$5', '$D$5')
        : buildCategoryHoursExpression_(personalCategories, '$B$5', '$D$5');
    const qualifiedDays = 'COUNTIFS($X$12:$X$377,">="&$B$5,$X$12:$X$377,"<"&$D$5,$AJ$12:$AJ$377,">0")';
    dashboard.getRange(item.row, 40).setFormula(
      '=IF(OR(NOT(ISNUMBER($B$5)),' + qualifiedDays + '=0),"",(' + classTotals + ')/24)'
    ).setNumberFormat('[h]:mm:ss');
    dashboard.getRange(item.row, 41).setFormula(
      '=IF(OR($AN' + item.row + '="",NOT(ISNUMBER($AK$55)),$AK$55=0),"",$AN' +
      item.row + '*24/$AK$55)'
    ).setNumberFormat('0.0%');
    dashboard.getRange(item.row, 42).setFormula(
      '=IFERROR(SUMPRODUCT(($X$12:$X$377>=$B$5)*($X$12:$X$377<$D$5)*$' +
      item.helperColumn + '$12:$' + item.helperColumn + '$377)/' + qualifiedDays + '/24,"")'
    ).setNumberFormat('[h]:mm:ss');
  });
  dashboard.getRange('AM6:AT6').merge().setFormula(
    '=IF(COUNTIF($AJ$12:$AJ$377,">0")=0,"No productivity records in the selected period",' +
    '"Daily averages include "&COUNTIFS($X$12:$X$377,">="&$B$5,$X$12:$X$377,"<"&$D$5,' +
    '$AJ$12:$AJ$377,">0")&" eligible days. Custom-range daily averages include the first 366 days.")'
  ).setFontColor('#66717c').setFontSize(9);
  dashboard.getRange('AM65:AR65').merge()
    .setValue('Morning routine analysis (selected period)')
    .setBackground('#edf1f4')
    .setFontWeight('bold');
  dashboard.getRange('AM66:AR66').setValues([[
    'Wake-up date',
    'Wake-up time',
    'First productive activity',
    'Routine elapsed (minutes)',
    'Recorded activities (minutes)',
    'Entertainment (minutes)'
  ]]).setBackground('#edf1f4').setFontWeight('bold').setWrap(true);
  dashboard.getRange('AM67').setFormula(
    '=IFERROR(SORT(FILTER({' +
    '\'Sleep Log\'!$A$2:$A$5000,\'Sleep Log\'!$C$2:$C$5000,' +
    '\'Sleep Log\'!$G$2:$G$5000,\'Sleep Log\'!$H$2:$H$5000,' +
    '\'Sleep Log\'!$I$2:$I$5000,\'Sleep Log\'!$J$2:$J$5000},' +
    '\'Sleep Log\'!$C$2:$C$5000>=$B$5,\'Sleep Log\'!$C$2:$C$5000<$D$5),1,FALSE),' +
    '"No sleep records in the selected period")'
  );
  dashboard.getRange('AM67:AM6000').setNumberFormat('yyyy-mm-dd');
  dashboard.getRange('AN67:AO6000').setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  dashboard.getRange('AP67:AR6000').setNumberFormat('0.00');
  dashboard.getRange('AM65:AR66').setWrap(true);
  dashboard.getRange('AM1:AP6').setVerticalAlignment('middle');
  dashboard.getRange('AM2:AP5').setBorder(
    true, true, true, true, true, true, '#d6dce1', SpreadsheetApp.BorderStyle.SOLID
  );
  dashboard.getRange('E4').setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  dashboard.getRange('H4').setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  dashboard.getRange('I13:J6000').setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  dashboard.getRange('P13:Q6000').setNumberFormat('yyyy-mm-dd h:mm:ss AM/PM');
  dashboard.getRange('AM1:AT1000').setFontFamily('Arial').setVerticalAlignment('middle');
  markerCell.setValue(marker);
  dashboard.hideColumns(24, 15);
}

function buildCategoryHoursExpression_(categories, startExpression, endExpression) {
  if (!categories.length) {
    return '0';
  }
  return categories.map(function (category) {
    return buildTrackedHoursExpression_(
      startExpression,
      endExpression,
      '"' + String(category).replace(/"/g, '""') + '"'
    );
  }).join('+');
}

function buildTrackedDurationFormula_(startExpression, endExpression) {
  return '=IFERROR((' + buildTrackedHoursExpression_(startExpression, endExpression) + ')/24,0)';
}

function buildTrackedHoursExpression_(startExpression, endExpression, categoryCell) {
  const segmentStarts = "'Session Segments'!$C$2:$C$5000";
  const segmentEnds = 'IF(\'Session Segments\'!$D$2:$D$5000="",NOW(),\'Session Segments\'!$D$2:$D$5000)';
  const categoryFilter = categoryCell
    ? '*(' + "'Session Segments'!$B$2:$B$5000=" + categoryCell + ')'
    : '';
  return 'SUMPRODUCT((' + "'Session Segments'!$A$2:$A$5000" + '<>"")' + categoryFilter +
    '*(' + segmentStarts + '<' + endExpression + ')' +
    '*(' + segmentEnds + '>' + startExpression + ')' +
    '*(IF(' + segmentEnds + '<' + endExpression + ',' + segmentEnds + ',' + endExpression + ')' +
    '-IF(' + segmentStarts + '>' + startExpression +
    ',' + segmentStarts + ',' + startExpression + '))*24)';
}

function buildSessionCountFormula_(startExpression, endExpression) {
  const segmentIds = "'Session Segments'!$A$2:$A$5000";
  const segmentStarts = "'Session Segments'!$C$2:$C$5000";
  const segmentEnds = 'IF(\'Session Segments\'!$D$2:$D$5000="",NOW(),\'Session Segments\'!$D$2:$D$5000)';
  return '=IF(NOT(ISNUMBER(' + startExpression + ')),"",IFERROR(COUNTUNIQUE(FILTER(' +
    segmentIds + ',' + segmentIds + '<>"",' + segmentStarts + '<' + endExpression +
    ',' + segmentEnds + '>' + startExpression + ')),0))';
}

function initializeDashboardSessionViews_(dashboard) {
  const segmentIds = "'Session Segments'!$A$2:$A$5000";
  const segmentEnds = "'Session Segments'!$D$2:$D$5000";
  dashboard.getRange('I8:N9').setFormula(
    '=IF(COUNTIFS(' + segmentIds + ',"<>",' + segmentEnds +
    ',"")=0,"No active session",' + buildActiveSessionDurationFormula_() + ')'
  );
  dashboard.getRange('I13').setFormula(
    buildSegmentTimelineFormula_('$B$5', '$D$5', true)
  );
  dashboard.getRange('P13').setFormula(
    buildSegmentTimelineFormula_(null, null, false)
  );
}

function buildSegmentTimelineFormula_(rangeStart, rangeEnd, ascending) {
  const segmentIds = "'Session Segments'!$A$2:$A$5000";
  const categories = "'Session Segments'!$B$2:$B$5000";
  const starts = "'Session Segments'!$C$2:$C$5000";
  const rawEnds = "'Session Segments'!$D$2:$D$5000";
  const ends = 'IF(' + rawEnds + '="",NOW(),' + rawEnds + ')';
  const activityLookup = 'IFERROR(VLOOKUP(' + segmentIds +
    ',{Sessions!$A$2:$A$5000,Sessions!$B$2:$B$5000},2,FALSE),"")';
  const sessionEndLookup = 'IFERROR(VLOOKUP(' + segmentIds +
    ',{Sessions!$A$2:$A$5000,Sessions!$E$2:$E$5000},2,FALSE),"")';
  const sleepWake = 'IF(' + sessionEndLookup + '="", ' + ends + ',' + sessionEndLookup + ')';
  const entries = '{' + starts + ',' + ends + ',' + activityLookup + ',' +
    categories + ',' + ends + '-' + starts + '}';
  const overlapsRange = '((' + categories + '<>"Sleep")*(' + starts + '<' + rangeEnd +
    ')*(' + ends + '>' + rangeStart + '))+((' + categories + '="Sleep")*(' +
    sleepWake + '>=' + rangeStart + ')*(' + sleepWake + '<' + rangeEnd + '))';
  const filters = segmentIds + '<>"",' + overlapsRange + '>0';
  const sort = 'SORT(FILTER(' + entries + ',' + filters + '),1,' +
    (ascending ? 'TRUE' : 'FALSE') + ')';
  if (rangeStart === null || rangeEnd === null) {
    return '=IFERROR(ARRAY_CONSTRAIN(' + sort + ',10,5),"No sessions yet")';
  }
  return '=IF(NOT(ISNUMBER(' + rangeStart + ')),"Choose valid custom dates",' +
    'IFERROR(' + sort + ',"No sessions in this date range"))';
}

function buildActiveSessionDurationFormula_() {
  const segmentIds = "'Session Segments'!$A$2:$A$5000";
  const segmentStarts = "'Session Segments'!$C$2:$C$5000";
  const segmentEndValues = "'Session Segments'!$D$2:$D$5000";
  const segmentEnds = 'IF(' + segmentEndValues + '="",NOW(),' + segmentEndValues + ')';
  const activeSessionId = 'INDEX(FILTER(' + segmentIds + ',' + segmentIds +
    '<>"",' + segmentEndValues + '=""),1)';
  return 'IFERROR(SUMPRODUCT((' + segmentIds + '=' + activeSessionId + ')*' +
    '(' + segmentStarts + '<NOW())*(' + segmentEnds + '-' + segmentStarts + ')),0)';
}

function sessionWorkIntervals_(session, now) {
  const sessionStart = new Date(session.startTime).getTime();
  const sessionEnd = session.endTime ? new Date(session.endTime).getTime() : now;
  if (!Array.isArray(session.segments) || session.segments.length === 0) {
    return session.status !== 'Paused' &&
      Number.isFinite(sessionStart) &&
      Number.isFinite(sessionEnd) &&
      sessionEnd > sessionStart
      ? [{ start: sessionStart, end: sessionEnd }]
      : [];
  }

  return session.segments.map(function (segment) {
    const start = new Date(segment.startTime).getTime();
    const end = segment.endTime ? new Date(segment.endTime).getTime() :
      (session.status === 'Active' ? now : start);
    return { start: start, end: end };
  }).filter(function (interval) {
    return Number.isFinite(interval.start) && Number.isFinite(interval.end) &&
      interval.end > interval.start;
  }).sort(function (a, b) { return a.start - b.start; });
}

function sessionInterruptionMinutes_(session, allSessions) {
  const interruptionOverrideSeconds = sessionInterruptionOverrideSeconds_(session);
  if (interruptionOverrideSeconds !== null) {
    return interruptionOverrideSeconds / 60;
  }
  const now = Date.now();
  const sessionStart = new Date(session.startTime).getTime();
  const sessionEnd = session.endTime ? new Date(session.endTime).getTime() : now;
  if (!Number.isFinite(sessionStart) || !Number.isFinite(sessionEnd) ||
      sessionEnd <= sessionStart || !Array.isArray(session.segments) ||
      session.segments.length === 0) {
    return Math.max(0, Number(session.interruptionMinutes) || 0);
  }

  const workIntervals = sessionWorkIntervals_(session, now);

  let cursor = sessionStart;
  const pauseIntervals = [];
  workIntervals.forEach(function (interval) {
    const start = Math.max(sessionStart, interval.start);
    const end = Math.min(sessionEnd, interval.end);
    if (start > cursor) {
      pauseIntervals.push({ start: cursor, end: start });
    }
    cursor = Math.max(cursor, end);
  });
  if (cursor < sessionEnd) {
    pauseIntervals.push({ start: cursor, end: sessionEnd });
  }

  const otherIntervals = allSessions.filter(function (other) {
    return other.id !== session.id;
  }).reduce(function (intervals, other) {
    return intervals.concat(sessionWorkIntervals_(other, now));
  }, []);

  const recordedDuringPauses = pauseIntervals.reduce(function (total, pause) {
    const overlaps = otherIntervals.map(function (interval) {
      return {
        start: Math.max(pause.start, interval.start),
        end: Math.min(pause.end, interval.end)
      };
    }).filter(function (interval) { return interval.end > interval.start; })
      .sort(function (a, b) { return a.start - b.start; });
    let covered = 0;
    let current = overlaps[0];
    if (!current) {
      return total;
    }
    overlaps.slice(1).forEach(function (interval) {
      if (interval.start <= current.end) {
        current.end = Math.max(current.end, interval.end);
      } else {
        covered += current.end - current.start;
        current = interval;
      }
    });
    covered += current.end - current.start;
    return total + covered;
  }, 0);
  return Math.max(
    0,
    Number(session.interruptionMinutes) - recordedDuringPauses / 60000
  );
}

function sessionInterruptionMinutesForSessions_(sessions) {
  const now = Date.now();
  const prepared = sessions.map(function (session) {
    const start = new Date(session.startTime).getTime();
    const end = session.endTime ? new Date(session.endTime).getTime() : now;
    return {
      session: session,
      start: start,
      end: end,
      workIntervals: sessionWorkIntervals_(session, now)
    };
  });
  const allWorkIntervals = prepared.reduce(function (intervals, item) {
    return intervals.concat(item.workIntervals);
  }, []).sort(function (a, b) { return a.start - b.start; });
  const mergedWorkIntervals = [];
  allWorkIntervals.forEach(function (interval) {
    const previous = mergedWorkIntervals[mergedWorkIntervals.length - 1];
    if (previous && interval.start <= previous.end) {
      previous.end = Math.max(previous.end, interval.end);
    } else {
      mergedWorkIntervals.push({ start: interval.start, end: interval.end });
    }
  });

  return prepared.map(function (item) {
    const session = item.session;
    const interruptionOverrideSeconds = sessionInterruptionOverrideSeconds_(session);
    if (interruptionOverrideSeconds !== null) {
      return Object.assign({}, session, {
        interruptionMinutes: interruptionOverrideSeconds / 60
      });
    }
    if (!Number.isFinite(item.start) || !Number.isFinite(item.end) ||
        item.end <= item.start || !Array.isArray(session.segments) ||
        session.segments.length === 0) {
      return Object.assign({}, session, {
        interruptionMinutes: Math.max(0, Number(session.interruptionMinutes) || 0)
      });
    }

    let cursor = item.start;
    const pauseIntervals = [];
    item.workIntervals.forEach(function (interval) {
      const start = Math.max(item.start, interval.start);
      const end = Math.min(item.end, interval.end);
      if (start > cursor) {
        pauseIntervals.push({ start: cursor, end: start });
      }
      cursor = Math.max(cursor, end);
    });
    if (cursor < item.end) {
      pauseIntervals.push({ start: cursor, end: item.end });
    }

    let coveredMilliseconds = 0;
    let intervalIndex = 0;
    pauseIntervals.forEach(function (pause) {
      while (intervalIndex < mergedWorkIntervals.length &&
          mergedWorkIntervals[intervalIndex].end <= pause.start) {
        intervalIndex += 1;
      }
      for (let index = intervalIndex;
        index < mergedWorkIntervals.length &&
          mergedWorkIntervals[index].start < pause.end;
        index += 1) {
        coveredMilliseconds += Math.max(
          0,
          Math.min(pause.end, mergedWorkIntervals[index].end) -
            Math.max(pause.start, mergedWorkIntervals[index].start)
        );
      }
    });

    return Object.assign({}, session, {
      interruptionMinutes: Math.max(
        0,
        Number(session.interruptionMinutes) - coveredMilliseconds / 60000
      )
    });
  });
}

function sessionDateFor_(category, startTime, endTime) {
  const date = String(category).trim().toLowerCase() === 'sleep' && endTime
    ? endTime
    : startTime;
  return Utilities.formatDate(date, TIME_ZONE, 'yyyy-MM-dd');
}

function validateSessionInput_(payload) {
  if (!payload || typeof payload !== 'object') {
    throw new Error('Session details are required.');
  }

  if (typeof payload.activity !== 'string' || payload.activity.trim() === '') {
    throw new Error('Enter an activity description before starting.');
  }
  const activity = payload.activity.trim();
  if (activity.length > 500) {
    throw new Error('Activity descriptions must be 500 characters or fewer.');
  }
  if (payload.details !== undefined &&
      payload.details !== null &&
      typeof payload.details !== 'string') {
    throw new Error('Session details must be text.');
  }
  const details = typeof payload.details === 'string'
    ? payload.details.trim()
    : '';
  if (details.length > 2000) {
    throw new Error('Session details must be 2,000 characters or fewer.');
  }

  if (typeof payload.category !== 'string' ||
      getConfiguredCategories_().indexOf(payload.category) === -1) {
    throw new Error('Choose a valid activity category.');
  }

  const timerMode = payload.timerMode === undefined ? 'stopwatch' : payload.timerMode;
  if (timerMode !== 'stopwatch' && timerMode !== 'timer') {
    throw new Error('Choose Stopwatch or Timer mode.');
  }

  let estimatedDurationSeconds = null;
  if (payload.estimatedDurationSeconds !== undefined &&
      payload.estimatedDurationSeconds !== null &&
      payload.estimatedDurationSeconds !== '') {
    estimatedDurationSeconds = Number(payload.estimatedDurationSeconds);
  } else if (payload.estimatedDurationMinutes !== undefined &&
      payload.estimatedDurationMinutes !== null &&
      payload.estimatedDurationMinutes !== '') {
    const estimatedDurationMinutes = Number(payload.estimatedDurationMinutes);
    if (!Number.isInteger(estimatedDurationMinutes)) {
      throw new Error('Estimated duration must be a whole number of minutes.');
    }
    estimatedDurationSeconds = estimatedDurationMinutes * 60;
  }
  if (estimatedDurationSeconds !== null &&
      (!Number.isInteger(estimatedDurationSeconds) ||
       estimatedDurationSeconds < 1 ||
       estimatedDurationSeconds > 24 * 60 * 60)) {
    throw new Error('Estimated duration must be from 1 second to 24 hours.');
  }
  if (timerMode === 'timer' && estimatedDurationSeconds === null) {
    throw new Error('Set a timer duration before starting.');
  }

  return {
    activity: activity,
    details: details || null,
    category: payload.category,
    timerMode: timerMode,
    estimatedDurationMinutes: estimatedDurationSeconds === null
      ? null
      : Math.floor(estimatedDurationSeconds / 60),
    estimatedDurationSeconds: estimatedDurationSeconds
  };
}

function getPersonalCategories_(sessionRecords, configuredCategories) {
  const categories = (configuredCategories || getConfiguredCategories_())
    .concat((sessionRecords || readSessionRecords_(getSessionsSheet_())).map(function (record) {
      return String(record.category || '').trim();
    }))
    .concat(['Other', 'Family', 'Personal']);
  const specialCategories = PRODUCTIVE_CATEGORIES.concat(UNPRODUCTIVE_CATEGORIES)
    .map(function (category) { return category.toLowerCase(); });
  const seen = new Set();
  return Array.from(new Set(categories))
    .filter(function (category) {
      const normalized = category.toLowerCase();
      if (normalized === 'sleep' ||
          specialCategories.indexOf(normalized) !== -1 ||
          seen.has(normalized)) {
        return false;
      }
      seen.add(normalized);
      return true;
    });
}

function getConfiguredCategories_() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  const dashboard = spreadsheet.getSheetByName(DASHBOARD_SHEET_NAME);
  if (!dashboard) {
    throw new Error('The Dashboard sheet is missing. Run createDashboardSheet_ from the Apps Script editor.');
  }
  const categories = readDashboardCategories_(dashboard).filter(function (category) {
    return category.toLowerCase() !== 'other';
  });
  if (categories.length === 0) {
    throw new Error('Add at least one category other than Other to the Dashboard before tracking time.');
  }
  const sleepCategoryIndex = categories.findIndex(function (category) {
    return category.toLowerCase() === 'sleep';
  });
  if (sleepCategoryIndex === -1) {
    categories.push('Sleep');
  } else {
    categories[sleepCategoryIndex] = 'Sleep';
  }
  return categories;
}

function readDashboardCategories_(dashboard) {
  const categories = dashboard
    .getRange(CATEGORY_START_ROW, 1, CATEGORY_CAPACITY, 1)
    .getDisplayValues()
    .map(function (values) { return String(values[0]).trim(); })
    .filter(function (category) { return category !== ''; });
  const normalizedCategories = categories.map(function (category) {
    return category.toLowerCase();
  });
  if (new Set(normalizedCategories).size !== categories.length) {
    throw new Error('The Dashboard category list contains duplicate names.');
  }
  return categories;
}

function validateSessionId_(sessionId) {
  if (typeof sessionId !== 'string' || !/^[A-Za-z0-9_-]{8,100}$/.test(sessionId)) {
    throw new Error('The session request ID is invalid.');
  }
  return sessionId;
}

function parseClientTimestamp_(value, label) {
  if (typeof value !== 'string' || value.trim() === '') {
    throw new Error('A valid ' + label + ' is required.');
  }
  const timestamp = new Date(value);
  if (isNaN(timestamp.getTime())) {
    throw new Error('The ' + label + ' is invalid.');
  }
  return timestamp;
}


