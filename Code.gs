const SPREADSHEET_ID = '1bW9O3WJMCha7Wj39Mg_pC4RRi04_RHBFTVRpvXr4jwA';
const SESSIONS_SHEET_NAME = 'Sessions';
const TIME_ZONE = 'Asia/Kolkata';
const DASHBOARD_SHEET_NAME = 'Dashboard';
const SLEEP_SHEET_NAME = 'Sleep Log';
const CATEGORY_START_ROW = 12;
const CATEGORY_CAPACITY = 32;
const SLEEP_HEADERS = [
  'Wake-up Date',
  'Sleep Start',
  'Wake-up Time',
  'Total Sleep in Minutes',
  'Sleep Quality (1-5)'
];
const SESSION_HEADERS = [
  'Session ID',
  'Activity',
  'Category',
  'Start Time',
  'End Time',
  'Duration in Minutes',
  'Date',
  'Status',
  'Estimated Duration in Minutes',
  'Timer Mode'
];
const SESSION_CATEGORIES = ['Business', 'Studies', 'Entertainment', 'Personal', 'Sleep', 'Family'];
const PRODUCTIVE_CATEGORIES = ['Business', 'Studies', 'Personal'];

function doGet() {
  const template = HtmlService.createTemplateFromFile('PersonalTimeTrackerLegacyWeb');
  template.webClientId = GOOGLE_WEB_CLIENT_ID;
  return template.evaluate()
    .setTitle('Personal Time Tracker (Legacy Web)')
    .addMetaTag('viewport', 'width=device-width, initial-scale=1');
}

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
    initializeDashboardSleepSection_(dashboard);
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
  const sessionId = payload.sessionId === undefined
    ? Utilities.getUuid()
    : validateSessionId_(payload.sessionId);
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
    const records = readSessionRecords_(sheet);
    const segments = readSessionSegments_(segmentsSheet);
    const existingSession = records.find(function (record) { return record.id === sessionId; });
    if (existingSession) {
      if (existingSession.activity !== sessionInput.activity ||
          existingSession.category !== sessionInput.category ||
          (existingSession.timerMode || 'stopwatch') !== sessionInput.timerMode ||
          (existingSession.estimatedDurationMinutes === '' ||
           existingSession.estimatedDurationMinutes === null
            ? null
            : Number(existingSession.estimatedDurationMinutes)) !==
            sessionInput.estimatedDurationMinutes) {
        throw new Error('This request ID is already associated with a different session.');
      }
      return toSessionObject_(
        existingSession,
        sessionSegmentsFor_(segments, sessionId)
      );
    }

    if (records.some(function (record) {
      return record.status === 'Active' || record.status === 'Paused';
    })) {
      throw new Error('A session is already active. Stop it before starting another.');
    }

    const session = {
      id: sessionId,
      activity: sessionInput.activity,
      category: sessionInput.category,
      timerMode: sessionInput.timerMode,
      estimatedDurationMinutes: sessionInput.estimatedDurationMinutes,
      startTime: startTime.toISOString(),
      endTime: null,
      durationMinutes: null,
      date: Utilities.formatDate(startTime, TIME_ZONE, 'yyyy-MM-dd'),
      status: 'Active'
    };

    sheet.appendRow([
      session.id,
      session.activity,
      session.category,
      startTime,
      '',
      '',
      session.date,
      session.status,
      session.estimatedDurationMinutes === null ? '' : session.estimatedDurationMinutes,
      session.timerMode
    ]);
    const row = sheet.getLastRow();
    sheet.getRange(row, 4).setNumberFormat('yyyy-mm-dd hh:mm:ss');
    sheet.getRange(row, 7).setNumberFormat('yyyy-mm-dd');
    segmentsSheet.appendRow([session.id, session.category, startTime, '']);
    const segmentRow = segmentsSheet.getLastRow();
    segmentsSheet.getRange(segmentRow, 3).setNumberFormat('yyyy-mm-dd hh:mm:ss');
    SpreadsheetApp.flush();
    return toSessionObject_(Object.assign({}, session, {
      rowNumber: row,
      startTime: startTime,
      endTime: '',
      durationMinutes: '',
      estimatedDurationMinutes: sessionInput.estimatedDurationMinutes,
      timerMode: sessionInput.timerMode
    }), [{
      startTime: startTime,
      endTime: null
    }]);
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
    const records = readSessionRecords_(sheet);
    const record = records.find(function (item) { return item.id === sessionId; });

    if (!record) {
      throw new Error('The requested session was not found.');
    }
    if (record.status === 'Completed') {
      return toSessionObject_(
        record,
        sessionSegmentsFor_(readSessionSegments_(segmentsSheet), sessionId)
      );
    }
    if (record.status !== 'Active' && record.status !== 'Paused') {
      throw new Error('The requested session is not active.');
    }

    const activeRecords = records.filter(function (item) {
      return item.status === 'Active' || item.status === 'Paused';
    });
    if (activeRecords.length !== 1) {
      throw new Error('The Sessions sheet does not contain exactly one active session.');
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
    sheet.getRange(record.rowNumber, 5, 1, 4).setValues([[
      endTime,
      durationMinutes,
      record.date,
      'Completed'
    ]]);
    sheet.getRange(record.rowNumber, 5).setNumberFormat('yyyy-mm-dd hh:mm:ss');
    sheet.getRange(record.rowNumber, 6).setNumberFormat('0.00');
    sheet.getRange(record.rowNumber, 7).setNumberFormat('yyyy-mm-dd');
    SpreadsheetApp.flush();

    return toSessionObject_(Object.assign({}, record, {
      endTime: endTime,
      durationMinutes: durationMinutes,
      status: 'Completed'
    }), segments);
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
    const sessionsSheet = getSessionsSheet_();
    const segmentsSheet = getSessionSegmentsSheet_();
    const records = readSessionRecords_(sessionsSheet);
    const recordsById = new Map(records.map(function (record) {
      return [String(record.id), record];
    }));
    const recordsToDelete = uniqueIds.map(function (sessionId) {
      const record = recordsById.get(sessionId);
      if (!record) {
        throw new Error('A selected session was not found. Refresh the session list and try again.');
      }
      if (record.status !== 'Completed') {
        throw new Error('Only completed sessions can be deleted.');
      }
      return record;
    });

    const sessionIdSet = new Set(uniqueIds);
    readSessionSegments_(segmentsSheet)
      .filter(function (segment) { return sessionIdSet.has(segment.sessionId); })
      .map(function (segment) { return segment.rowNumber; })
      .sort(function (a, b) { return b - a; })
      .forEach(function (rowNumber) { segmentsSheet.deleteRow(rowNumber); });

    recordsToDelete
      .map(function (record) { return record.rowNumber; })
      .sort(function (a, b) { return b - a; })
      .forEach(function (rowNumber) { sessionsSheet.deleteRow(rowNumber); });

    SpreadsheetApp.flush();
    return { deletedCount: uniqueIds.length };
  } finally {
    lock.releaseLock();
  }
}

function readSessionRecords_(sheet) {
  const sessionsSheet = sheet || getSessionsSheet_();
  const lastRow = sessionsSheet.getLastRow();
  if (lastRow < 2) {
    return [];
  }

  return sessionsSheet.getRange(2, 1, lastRow - 1, SESSION_HEADERS.length)
    .getValues()
    .map(function (values, index) {
      return {
        rowNumber: index + 2,
        id: values[0],
        activity: values[1],
        category: values[2],
        startTime: values[3],
        endTime: values[4],
        durationMinutes: values[5],
        date: values[6],
        status: values[7],
        estimatedDurationMinutes: values[8],
        timerMode: values[9]
      };
    })
    .filter(function (record) {
      return record.id !== '' && record.id !== null;
    });
}

function toSessionObject_(record, sessionSegments) {
  if (!(record.startTime instanceof Date) || isNaN(record.startTime.getTime())) {
    throw new Error('Session ' + record.id + ' has an invalid start time.');
  }

  const isActive = record.status === 'Active' || record.status === 'Paused';
  const endTime = isActive || record.endTime === '' || record.endTime === null
    ? null
    : toValidDate_(record.endTime, 'end time for session ' + record.id);
  const segments = sessionSegments || [];
  const durationMinutes = isActive
    ? sessionElapsedMilliseconds_(segments, new Date()) / 60000
    : record.durationMinutes === '' || record.durationMinutes === null
      ? null
      : Number(record.durationMinutes);
  const estimatedDurationMinutes =
    record.estimatedDurationMinutes === '' || record.estimatedDurationMinutes === null
      ? null
      : Number(record.estimatedDurationMinutes);
  const totalElapsedMilliseconds = Math.max(
    0,
    (endTime || new Date()).getTime() - record.startTime.getTime()
  );
  const date = record.date instanceof Date
    ? Utilities.formatDate(record.date, TIME_ZONE, 'yyyy-MM-dd')
    : String(record.date);

  return {
    id: String(record.id),
    activity: String(record.activity),
    category: String(record.category),
    startTime: record.startTime.toISOString(),
    endTime: endTime ? endTime.toISOString() : null,
    durationMinutes: durationMinutes,
    estimatedDurationMinutes: estimatedDurationMinutes,
    timerMode: record.timerMode === 'timer' ? 'timer' : 'stopwatch',
    interruptionMinutes: Math.max(0, totalElapsedMilliseconds / 60000 - (durationMinutes || 0)),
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
  const date = value instanceof Date ? value : new Date(value);
  if (isNaN(date.getTime())) {
    throw new Error('The ' + label + ' is invalid.');
  }
  return date;
}

function getSessionsSheet_() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  const sheet = spreadsheet.getSheetByName(SESSIONS_SHEET_NAME);
  if (!sheet) {
    throw new Error('The required Sessions sheet was not found.');
  }

  const legacyHeaderCount = 8;
  const headers = sheet.getRange(1, 1, 1, SESSION_HEADERS.length).getValues()[0];
  const legacyHeadersMatch = SESSION_HEADERS.slice(0, legacyHeaderCount)
    .every(function (header, index) { return headers[index] === header; });
  if (!legacyHeadersMatch) {
    throw new Error('The Sessions sheet headers do not match the required schema.');
  }

  const extraHeaders = SESSION_HEADERS.slice(legacyHeaderCount);
  const existingExtraHeaders = headers.slice(legacyHeaderCount);
  const extraHeadersAreBlank = existingExtraHeaders.every(function (header) {
    return header === '' || header === null;
  });
  const extraHeadersMatch = extraHeaders.every(function (header, index) {
    return existingExtraHeaders[index] === header;
  });
  if (extraHeadersAreBlank) {
    if (sheet.getLastRow() > 1) {
      const metadataRows = sheet.getRange(
        2,
        legacyHeaderCount + 1,
        sheet.getLastRow() - 1,
        extraHeaders.length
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
      legacyHeaderCount + 1,
      1,
      extraHeaders.length
    );
    extraHeaderRange.setValues([extraHeaders]);
    extraHeaderRange.setFontWeight('bold');
    extraHeaderRange.setBackground('#edf1f4');
    sheet.setColumnWidth(legacyHeaderCount + 1, 175);
    sheet.setColumnWidth(legacyHeaderCount + 2, 105);
    if (sheet.getLastRow() > 1) {
      sheet.getRange(2, legacyHeaderCount + 1, sheet.getLastRow() - 1, 1)
        .setNumberFormat('0');
    }
  } else if (!extraHeadersMatch) {
    throw new Error('The Sessions sheet metadata columns do not match the required schema.');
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
    sheet.getRange('B:C').setNumberFormat('yyyy-mm-dd hh:mm');
    sheet.getRange('D:D').setNumberFormat('0');
    sheet.getRange('E:E').setNumberFormat('0');
    sheet.getRange(1, 1, 1, SLEEP_HEADERS.length)
      .setFontWeight('bold')
      .setBackground('#edf1f4');
  }

  sheet.setFrozenRows(0);
  const headers = sheet.getRange(1, 1, 1, SLEEP_HEADERS.length).getValues()[0];
  if (!SLEEP_HEADERS.every(function (header, index) { return headers[index] === header; })) {
    throw new Error('The Sleep Log headers do not match the required schema.');
  }
  return sheet;
}

function getSleepSheet_() {
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
  const sheet = spreadsheet.getSheetByName(SLEEP_SHEET_NAME);
  if (!sheet) {
    throw new Error('The Sleep Log sheet was not found. Run setupSleepTracking_ from the Apps Script editor.');
  }
  const headers = sheet.getRange(1, 1, 1, SLEEP_HEADERS.length).getValues()[0];
  if (!SLEEP_HEADERS.every(function (header, index) { return headers[index] === header; })) {
    throw new Error('The Sleep Log headers do not match the required schema.');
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
        quality: row[4] === '' ? '' : String(row[4])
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
    const lastRow = sheet.getLastRow();
    let matchingRow = 0;
    if (lastRow >= 2) {
      const dates = sheet.getRange(2, 1, lastRow - 1, 1).getValues();
      dates.forEach(function (values, index) {
        const rowDate = values[0] instanceof Date
          ? Utilities.formatDate(values[0], TIME_ZONE, 'yyyy-MM-dd')
          : String(values[0]);
        if (rowDate === record.wakeUpDate) {
          if (matchingRow) {
            throw new Error('The Sleep Log contains duplicate entries for this wake-up date.');
          }
          matchingRow = index + 2;
        }
      });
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
    SpreadsheetApp.flush();
    return {
      wakeUpDate: record.wakeUpDate,
      sleepStartTime: Utilities.formatDate(record.sleepStart, TIME_ZONE, 'HH:mm'),
      wakeUpTime: Utilities.formatDate(record.wakeUp, TIME_ZONE, 'HH:mm'),
      durationMinutes: record.durationMinutes,
      quality: record.quality === '' ? '' : String(record.quality),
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
  return {
    wakeUpDate: payload.wakeUpDate,
    wakeUpDateValue: wakeUpDateValue,
    sleepStart: sleepStart,
    wakeUp: wakeUp,
    durationMinutes: durationMinutes,
    quality: quality
  };
}

function createDashboardSheet_() {
  getSessionsSheet_();
  getSessionSegmentsSheet_();
  const spreadsheet = SpreadsheetApp.openById(SPREADSHEET_ID);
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

    dashboard.getCharts().forEach(function (chart) {
      dashboard.removeChart(chart);
    });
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
  dashboard.getRange('E4').setDataValidation(dateValidation).setNumberFormat('yyyy-mm-dd hh:mm:ss');
  dashboard.getRange('H4').setDataValidation(dateValidation).setNumberFormat('yyyy-mm-dd hh:mm:ss');
  dashboard.getRange('A5').setValue('Range starts');
  dashboard.getRange('B5').setFormula(
    '=IF($B$4="Custom Date Range",IF(AND(ISNUMBER($E$4),ISNUMBER($H$4),$E$4<=$H$4),$E$4,""),IF($B$4="Yesterday",TODAY()-1,IF($B$4="This Week",TODAY()-WEEKDAY(TODAY(),2)+1,IF($B$4="This Month",EOMONTH(TODAY(),-1)+1,IF($B$4="Last Week",TODAY()-WEEKDAY(TODAY(),2)-6,IF($B$4="Last Month",EOMONTH(TODAY(),-2)+1,TODAY()))))))'
  ).setNumberFormat('yyyy-mm-dd hh:mm:ss');
  dashboard.getRange('C5').setValue('Range ends');
  dashboard.getRange('D5').setFormula(
    '=IF($B$4="Custom Date Range",IF(AND(ISNUMBER($E$4),ISNUMBER($H$4),$E$4<=$H$4),$H$4+1/86400,""),IF(OR($B$4="This Week",$B$4="This Month"),TODAY()+1,IF($B$4="Yesterday",TODAY(),IF($B$4="Last Week",TODAY()-WEEKDAY(TODAY(),2)+1,IF($B$4="Last Month",EOMONTH(TODAY(),-1)+1,TODAY()+1)))))'
  ).setNumberFormat('yyyy-mm-dd hh:mm:ss');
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
      '=IF(COUNTIF(Sessions!$H$2:$H$5000,"Active")+COUNTIF(Sessions!$H$2:$H$5000,"Paused")=0,' +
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

  dashboard.showColumns(16, 6);
  dashboard.getRange('I11:N11').merge().setValue('Activity timeline (selected range)');
  dashboard.getRange('I12:N12').setValues([[
    'Start time', 'End time', 'Activity', 'Category', 'Duration', 'Status'
  ]]);
  dashboard.getRange('I13').setFormula(
    '=IF(NOT(ISNUMBER($B$5)),"Choose valid custom dates",IFERROR(SORT(FILTER({' +
    'Sessions!$D$2:$D$5000,Sessions!$E$2:$E$5000,Sessions!$B$2:$B$5000,' +
    'Sessions!$C$2:$C$5000,IF(Sessions!$E$2:$E$5000="",NOW()-Sessions!$D$2:$D$5000,' +
    'Sessions!$F$2:$F$5000/1440),Sessions!$H$2:$H$5000},' +
    'Sessions!$A$2:$A$5000<>"",Sessions!$D$2:$D$5000<$D$5,' +
    'IF(Sessions!$E$2:$E$5000="",NOW(),Sessions!$E$2:$E$5000)>$B$5),1,TRUE),' +
    '"No sessions in this date range"))'
  );
  dashboard.getRange('P11:U11').merge().setValue('Recent sessions (latest 10)');
  dashboard.getRange('P12:U12').setValues([[
    'Start time', 'End time', 'Activity', 'Category', 'Duration', 'Status'
  ]]);
  dashboard.getRange('P13').setFormula(
    '=IFERROR(ARRAY_CONSTRAIN(SORT(FILTER({' +
    'Sessions!$D$2:$D$5000,Sessions!$E$2:$E$5000,Sessions!$B$2:$B$5000,' +
    'Sessions!$C$2:$C$5000,IF(Sessions!$E$2:$E$5000="",NOW()-Sessions!$D$2:$D$5000,' +
    'Sessions!$F$2:$F$5000/1440),Sessions!$H$2:$H$5000},Sessions!$A$2:$A$5000<>""),1,FALSE),10,6),' +
    '"No sessions yet")'
  );
  dashboard.getRange('I11:N12')
    .setBackground('#edf1f4')
    .setFontWeight('bold');
  dashboard.getRange('P11:U12')
    .setBackground('#edf1f4')
    .setFontWeight('bold');
  dashboard.getRange('I13:J6000').setNumberFormat('yyyy-mm-dd hh:mm:ss');
  dashboard.getRange('M13:M6000').setNumberFormat('[h]:mm:ss');
  dashboard.getRange('P13:Q6000').setNumberFormat('yyyy-mm-dd hh:mm:ss');
  dashboard.getRange('T13:T6000').setNumberFormat('[h]:mm:ss');
  dashboard.getRange('I12:N6000').setWrap(true);
  dashboard.getRange('P12:U6000').setWrap(true);

  dashboard.insertChart(dashboard.newChart()
    .setChartType(Charts.ChartType.PIE)
    .addRange(dashboard.getRange('A11:B' + (CATEGORY_START_ROW + CATEGORY_CAPACITY - 1)))
    .setOption('title', 'Time by category')
    .setOption('pieHole', 0.62)
    .setOption('legend', { position: 'right' })
    .setOption('colors', ['#34495e', '#5d7488', '#8798a6', '#b0bbc4', '#d2d9de'])
    .setOption('width', 430)
    .setOption('height', 270)
    .setPosition(11, 3, 0, 0)
    .build());
  dashboard.insertChart(dashboard.newChart()
    .setChartType(Charts.ChartType.COLUMN)
    .addRange(dashboard.getRange('X11:Y377'))
    .setHiddenDimensionStrategy(Charts.ChartHiddenDimensionStrategy.SHOW_BOTH)
    .setOption('title', 'Daily time')
    .setOption('legend', { position: 'none' })
    .setOption('hAxis', { format: 'MMM d' })
    .setOption('vAxis', { title: 'Hours', format: '0.0' })
    .setOption('colors', ['#5d7488'])
    .setOption('width', 430)
    .setOption('height', 270)
    .setPosition(27, 3, 0, 0)
    .build());
  dashboard.hideColumns(24, 9);
  dashboard.getRange('A1:U1000').setFontFamily('Arial');
  dashboard.getRange('A1:U1000').setVerticalAlignment('middle');
  dashboard.setActiveRange(dashboard.getRange('A1'));
  dashboard.activate();
  SpreadsheetApp.flush();
  return 'Dashboard created or refreshed in the Personal Time Tracker spreadsheet.';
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
  if (dashboard.getRange('AF10').getValue() === 'sleep-productivity-v1') {
    return;
  }

  dashboard.getRange('A45:H45').merge()
    .setValue('Sleep & productivity (selected period)')
    .setBackground('#edf1f4')
    .setFontColor('#56616b')
    .setFontWeight('bold');
  dashboard.getRange('A46:B46').merge().setValue('Average sleep');
  dashboard.getRange('C46:D46').merge().setValue('Average productive time');
  dashboard.getRange('E46:F46').merge().setValue('Days with sleep');
  dashboard.getRange('A47:B48').merge()
    .setFormula('=IFERROR(AVERAGE($Z$12:$Z$377),"")')
    .setNumberFormat('0.00 "h"');
  dashboard.getRange('C47:D48').merge()
    .setFormula('=IFERROR(AVERAGE($AA$12:$AA$377),"")')
    .setNumberFormat('0.00 "h"');
  dashboard.getRange('E47:F48').merge()
    .setFormula('=COUNT($Z$12:$Z$377)')
    .setNumberFormat('0');
  dashboard.getRange('A46:F46')
    .setBackground('#edf1f4')
    .setFontWeight('bold')
    .setHorizontalAlignment('center');
  dashboard.getRange('A47:F48')
    .setBackground('#f7f9fa')
    .setFontSize(15)
    .setFontWeight('bold')
    .setHorizontalAlignment('center');

  dashboard.getRange('A50:C50').setValues([[
    'Sleep duration range', 'Avg. productive time (hours)', 'Days'
  ]]);
  dashboard.getRange('A51:A53').setValues([
    ['Less than 6 hours'],
    ['6–8 hours'],
    ['More than 8 hours']
  ]);
  for (let groupIndex = 0; groupIndex < 3; groupIndex += 1) {
    const row = groupIndex + 51;
    dashboard.getRange(row, 2).setFormula(
      '=IFERROR(AVERAGEIF($AB$12:$AB$377,$A' + row + ',$AA$12:$AA$377),"")'
    ).setNumberFormat('0.00');
    dashboard.getRange(row, 3).setFormula(
      '=COUNTIF($AB$12:$AB$377,$A' + row + ')'
    ).setNumberFormat('0');
  }
  dashboard.getRange('A50:C50')
    .setBackground('#edf1f4')
    .setFontWeight('bold');
  dashboard.getRange('A50:C53').setWrap(true);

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
  const sleepDateRange = "'Sleep Log'!$A$2:$A$5000";
  const sleepMinutesRange = "'Sleep Log'!$D$2:$D$5000";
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
  dashboard.hideColumns(24, 9);

  dashboard.insertChart(dashboard.newChart()
    .setChartType(Charts.ChartType.SCATTER)
    .addRange(dashboard.getRange('Z11:AA377'))
    .setHiddenDimensionStrategy(Charts.ChartHiddenDimensionStrategy.SHOW_BOTH)
    .setOption('title', 'Sleep vs. productive time')
    .setOption('hAxis', { title: 'Sleep (hours)' })
    .setOption('vAxis', { title: 'Productive time (hours)' })
    .setOption('width', 430)
    .setOption('height', 270)
    .setPosition(55, 1, 0, 0)
    .build());
  dashboard.insertChart(dashboard.newChart()
    .setChartType(Charts.ChartType.COLUMN)
    .addRange(dashboard.getRange('AD11:AE14'))
    .setHiddenDimensionStrategy(Charts.ChartHiddenDimensionStrategy.SHOW_BOTH)
    .setOption('title', 'Average productive time by sleep range')
    .setOption('legend', { position: 'none' })
    .setOption('vAxis', { title: 'Productive time (hours)' })
    .setOption('colors', ['#527b68'])
    .setOption('width', 430)
    .setOption('height', 270)
    .setPosition(55, 9, 0, 0)
    .build());
  dashboard.getRange('AF10').setValue('sleep-productivity-v1');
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

function buildActiveSessionDurationFormula_() {
  const activeSessionId = 'INDEX(FILTER(Sessions!$A$2:$A$5000,' +
    '((Sessions!$H$2:$H$5000="Active")+(Sessions!$H$2:$H$5000="Paused"))>0),1)';
  const segmentIds = "'Session Segments'!$A$2:$A$5000";
  const segmentStarts = "'Session Segments'!$C$2:$C$5000";
  const segmentEnds = 'IF(\'Session Segments\'!$D$2:$D$5000="",NOW(),\'Session Segments\'!$D$2:$D$5000)';
  return 'IFERROR(SUMPRODUCT((' + segmentIds + '=' + activeSessionId + ')*' +
    '(' + segmentStarts + '<NOW())*(' + segmentEnds + '-' + segmentStarts + ')),0)';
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

  if (typeof payload.category !== 'string' ||
      getConfiguredCategories_().indexOf(payload.category) === -1) {
    throw new Error('Choose a valid activity category.');
  }

  const timerMode = payload.timerMode === undefined ? 'stopwatch' : payload.timerMode;
  if (timerMode !== 'stopwatch' && timerMode !== 'timer') {
    throw new Error('Choose Stopwatch or Timer mode.');
  }

  let estimatedDurationMinutes = null;
  if (payload.estimatedDurationMinutes !== undefined &&
      payload.estimatedDurationMinutes !== null &&
      payload.estimatedDurationMinutes !== '') {
    estimatedDurationMinutes = Number(payload.estimatedDurationMinutes);
    if (!Number.isInteger(estimatedDurationMinutes) ||
        estimatedDurationMinutes < 1 ||
        estimatedDurationMinutes > 24 * 60) {
      throw new Error('Estimated duration must be from 1 minute to 24 hours.');
    }
  }
  if (timerMode === 'timer' && estimatedDurationMinutes === null) {
    throw new Error('Set a timer duration before starting.');
  }

  return {
    activity: activity,
    category: payload.category,
    timerMode: timerMode,
    estimatedDurationMinutes: estimatedDurationMinutes
  };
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


