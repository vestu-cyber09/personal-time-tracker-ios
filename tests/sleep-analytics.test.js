const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const script = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');

function makeContext(additionalContext = {}) {
  const context = {
    Charts: {
      ChartType: { COLUMN: 'COLUMN', PIE: 'PIE' },
      ChartHiddenDimensionStrategy: { SHOW_BOTH: 'SHOW_BOTH' }
    },
    Utilities: {
      parseDate(value, _timeZone, format) {
        const timestamp = format === 'yyyy-MM-dd'
          ? `${value}T00:00:00+05:30`
          : `${value.replace(' ', 'T')}:00+05:30`;
        return new Date(timestamp);
      }
    },
    ...additionalContext
  };
  vm.createContext(context);
  vm.runInContext(script, context);
  return context;
}

function makeSleepSheet(headers, existingRow = []) {
  const originalRow = existingRow.slice();
  const existingRows = existingRow.length ? [existingRow.slice()] : [];
  const headerRow = headers.slice();
  const writes = [];
  const charts = [];
  const sheet = {
    getRange(row, column, rowCount, columnCount) {
      return {
        getValues() {
          if (row === 1) {
            return [headerRow.concat(Array(Math.max(0, columnCount - headerRow.length)).fill('')).slice(0, columnCount)];
          }
          const result = [];
          for (let rowIndex = 0; rowIndex < rowCount; rowIndex += 1) {
            const values = row === 1
              ? headerRow
              : existingRows[row - 2 + rowIndex] || [];
            result.push(Array.from({ length: columnCount }, (_, columnIndex) =>
              values[column - 1 + columnIndex] ?? ''
            ));
          }
          return result;
        },
        getValue() {
          return (row === 1 ? headerRow : existingRows[row - 2] || [])[column - 1] ?? '';
        },
        setValues(values) {
          writes.push({ row, column, values });
          if (row === 1) {
            values[0].forEach((value, index) => {
              headerRow[column - 1 + index] = value;
            });
          } else {
            values.forEach((valueRow, rowIndex) => {
              const target = existingRows[row - 2 + rowIndex];
              valueRow.forEach((value, index) => {
                target[column - 1 + index] = value;
              });
            });
          }
          return this;
        },
        setFontWeight() { return this; },
        setBackground() { return this; },
        setNumberFormat() { return this; },
        setFormula() { return this; }
      };
    },
    getCharts() { return charts.slice(); },
    newChart() {
      const config = { ranges: [], options: {} };
      return {
        setChartType(type) { config.type = type; return this; },
        addRange(range) { config.ranges.push(range); return this; },
        setHiddenDimensionStrategy(value) { config.strategy = value; return this; },
        setOption(name, value) { config.options[name] = value; return this; },
        setPosition(row, column) { config.position = [row, column]; return this; },
        build() {
          return {
            config,
            getContainerInfo() {
              return {
                getAnchorRow() { return config.position[0]; },
                getAnchorColumn() { return config.position[1]; }
              };
            }
          };
        }
      };
    },
    insertChart(chart) { charts.push(chart); },
    getLastRow() { return existingRows.length ? 2 : 1; },
    setColumnWidth() {},
    setColumnWidths() {},
    setFrozenRows() {},
    getOriginalData() { return originalRow; },
    getCurrentData() { return existingRows[0]; },
    getHeaderData() { return headerRow; }
  };
  return { sheet, writes, charts };
}

{
  const context = makeContext();
  const record = context.validateSleepRecord_({
    wakeUpDate: '2026-12-11',
    sleepStartTime: '23:30',
    wakeUpTime: '07:30',
    sessionId: ''
  });

  assert.equal(record.sessionId, '');
  assert.equal(record.durationMinutes, 480);
  assert.equal(record.sleepStart.toISOString(), '2026-12-10T18:00:00.000Z');
  assert.equal(record.wakeUp.toISOString(), '2026-12-11T02:00:00.000Z');
}

{
  const context = makeContext();
  context.Utilities.formatDate = date => {
    return new Date(date.getTime() + 330 * 60 * 1000).toISOString().slice(0, 10);
  };
  const sleepStart = new Date('2026-12-10T18:00:00.000Z');
  const wakeUp = new Date('2026-12-11T02:00:00.000Z');
  const record = context.sleepRecordFromSession_({
    id: '11111111-1111-4111-8111-111111111111',
    category: 'Sleep',
    startTime: sleepStart,
    endTime: wakeUp
  });

  assert.equal(record.wakeUpDate, '2026-12-11');
  assert.equal(record.durationMinutes, 480);
  assert.equal(record.sleepStart.getTime(), sleepStart.getTime());
  assert.equal(record.wakeUp.getTime(), wakeUp.getTime());
  assert.equal(context.sessionDateFor_('Sleep', sleepStart, wakeUp), '2026-12-11');
  assert.equal(context.sessionDateFor_('Business', sleepStart, wakeUp), '2026-12-10');
}

{
  const context = makeContext();
  const business = {
    id: 'business',
    startTime: '2026-12-11T03:30:00.000Z',
    endTime: '2026-12-11T04:00:00.000Z',
    durationMinutes: 20,
    interruptionMinutes: 10,
    status: 'Completed',
    segments: [
      { startTime: '2026-12-11T03:30:00.000Z', endTime: '2026-12-11T03:40:00.000Z' },
      { startTime: '2026-12-11T03:50:00.000Z', endTime: '2026-12-11T04:00:00.000Z' }
    ]
  };
  const entertainment = {
    id: 'entertainment',
    startTime: '2026-12-11T03:40:00.000Z',
    endTime: '2026-12-11T03:50:00.000Z',
    durationMinutes: 10,
    interruptionMinutes: 0,
    status: 'Completed',
    segments: [
      { startTime: '2026-12-11T03:40:00.000Z', endTime: '2026-12-11T03:50:00.000Z' }
    ]
  };

  assert.equal(context.sessionInterruptionMinutes_(business, [business]), 10);
  assert.equal(
    context.sessionInterruptionMinutes_(business, [business, entertainment]),
    0
  );

  const paused = {
    id: 'paused',
    startTime: '2026-12-11T03:30:00.000Z',
    endTime: null,
    durationMinutes: 10,
    interruptionMinutes: 4,
    status: 'Paused',
    segments: [
      { startTime: '2026-12-11T03:30:00.000Z', endTime: '2026-12-11T03:40:00.000Z' }
    ]
  };
  const legacy = {
    id: 'legacy',
    startTime: '2026-12-11T03:30:00.000Z',
    endTime: '2026-12-11T03:40:00.000Z',
    interruptionMinutes: 3,
    status: 'Completed'
  };
  const sessions = [business, entertainment, paused, legacy];
  const batched = context.sessionInterruptionMinutesForSessions_(sessions);

  assert.deepEqual(
    Array.from(batched, session => session.interruptionMinutes),
    sessions.map(session =>
      context.sessionInterruptionMinutes_(session, sessions)
    )
  );
}

{
  const legacyHeaders = [
    'Wake-up Date',
    'Sleep Start',
    'Wake-up Time',
    'Total Sleep in Minutes',
    'Sleep Quality (1-5)'
  ];
  const legacyRow = ['2026-12-12', '2026-12-11 23:30', '2026-12-12 07:30', 480, 4];
  const { sheet, writes } = makeSleepSheet(legacyHeaders, legacyRow);
  const context = makeContext({
    SpreadsheetApp: {
      openById() {
        return { getSheetByName() { return sheet; } };
      }
    }
  });
  context.getSessionsSheet_ = () => ({});
  context.getSessionSegmentsSheet_ = () => ({});
  context.backfillSessionSegments_ = () => {};

  assert.equal(context.getOrCreateSleepSheet_({ getSheetByName() { return sheet; } }), sheet);
  assert.deepEqual(
    JSON.parse(JSON.stringify(writes[0].values[0])),
    [
      'Sleep Session ID',
      'First Productive Activity',
      'Morning Routine Elapsed in Minutes',
      'Morning Routine Activities in Minutes',
      'Morning Entertainment in Minutes',
      'Productive Time on Wake-up Date in Minutes'
    ]
  );
  assert.deepEqual(sheet.getOriginalData(), legacyRow);
  assert.equal(sheet.getCurrentData()[0].toISOString(), '2026-12-11T18:30:00.000Z');
  assert.equal(sheet.getCurrentData()[1].toISOString(), '2026-12-11T18:00:00.000Z');
  assert.equal(sheet.getCurrentData()[2].toISOString(), '2026-12-12T02:00:00.000Z');
}

{
  const existingHeaders = [
    'Wake-up Date',
    'Sleep Start',
    'Wake-up Time',
    'Total Sleep in Minutes',
    'Sleep Quality (1-5)',
    'Sleep Session ID'
  ];
  const existingRow = [
    '2026-12-12',
    '2026-12-11 23:30',
    '2026-12-12 07:30',
    480,
    4,
    'existing-session',
    'do not overwrite'
  ];
  const { sheet, writes } = makeSleepSheet(existingHeaders, existingRow);
  const context = makeContext();

  assert.throws(
    () => context.ensureSleepSheetHeaders_(sheet),
    /metadata columns contain existing data/
  );
  assert.deepEqual(writes, []);
  assert.equal(sheet.getHeaderData()[5], 'Sleep Session ID');
}

{
  const context = makeContext();
  context.getSessionSegmentsSheet_ = () => ({});
  const formulas = new Map();
  const sheet = {
    getRange(row, column) {
      return {
        setFormula(formula) {
          formulas.set(column, formula);
          return this;
        },
        setNumberFormat() { return this; }
      };
    }
  };

  context.writeSleepAnalysisFormulas_(sheet, 2);

  assert.match(formulas.get(7), /"Business"\)\+\(/);
  assert.match(formulas.get(7), /"Studies"/);
  assert.match(formulas.get(9), /"Sleep"/);
  assert.match(formulas.get(9), /"Entertainment"/);
  assert.match(formulas.get(10), /"Entertainment"/);
  assert.match(formulas.get(11), /\$A2\+1/);
}

{
  const context = makeContext();
  const formula = context.buildSegmentTimelineFormula_('$B$5', '$D$5', true);
  assert.match(formula, /'Session Segments'!\$C\$2:\$C\$5000/);
  assert.match(formula, /VLOOKUP/);
  assert.match(formula, /"Sleep"/);
  assert.match(formula, /'Session Segments'!\$D\$2:\$D\$5000/);
}

{
  const formulas = new Map();
  const values = new Map();
  const headers = [];
  const charts = [];
  const builtCharts = [];
  let targetContent = false;
  let compactSectionContents = 'empty';
  const oldSectionValues = Array.from({ length: 13 }, () => Array(8).fill(''));
  oldSectionValues[0][0] = 'Productivity classification (selected period)';
  oldSectionValues[10][0] = 'Morning routine analysis (selected period)';
  const dashboard = {
    getRange(first, second, _rowCount, _columnCount) {
      const key = typeof second === 'number' ? `R${first}C${second}` : first;
      return {
        getValue() { return values.get(key) ?? ''; },
        getValues() {
          if (key === 'AG11:AK11') {
            return [headers.slice()];
          }
          if (key === 'AG10:AL377') {
            return Array.from({ length: 368 }, () => Array(6).fill(''));
          }
          if (key === 'AM1:AT6') {
            const rows = Array.from({ length: 6 }, () => Array(8).fill(''));
            if (targetContent) {
              rows[0][0] = 'Existing user content';
            }
            return rows;
          }
          if (key === 'A75:H87') {
            return ['productivity-analytics-v1', 'productivity-analytics-v2',
              'productivity-analytics-v3', 'productivity-analytics-v4']
              .includes(values.get('AL10'))
              ? oldSectionValues
              : Array.from({ length: 13 }, () => Array(8).fill(''));
          }
          if (key === 'A55:H67') {
            const rows = Array.from({ length: 13 }, () => Array(8).fill(''));
            if (compactSectionContents === 'expected') {
              rows[0][0] = 'Productivity classification (selected period)';
              rows[10][0] = 'Morning routine analysis (selected period)';
            } else if (compactSectionContents === 'unexpected') {
              rows[0][0] = 'Unrelated user data';
            }
            return rows;
          }
          return [[]];
        },
        setValue(value) { values.set(key, value); return this; },
        setValues(rows) {
          if (key === 'AG11:AK11') {
            headers.splice(0, headers.length, ...rows[0]);
          }
          return this;
        },
        setFormula(formula) { formulas.set(key, formula); return this; },
        setFormulas(rows) {
          rows.forEach((columns, rowIndex) => {
            columns.forEach((formula, columnIndex) => {
              formulas.set(`R${first + rowIndex}C${second + columnIndex}`, formula);
            });
          });
          return this;
        },
        merge() { return this; },
        breakApart() { return this; },
        clearContent() { return this; },
        clearFormat() { return this; },
        setBackground() { return this; },
        setFontWeight() { return this; },
        setFontColor() { return this; },
        setFontFamily() { return this; },
        setFontSize() { return this; },
        setNumberFormat() { return this; },
        setVerticalAlignment() { return this; },
        setWrap() { return this; },
        setBorder() { return this; }
      };
    },
    getCharts() { return charts.slice(); },
    newChart() {
      const config = { position: { row: 0, column: 0 }, options: {} };
      return {
        setChartType(type) { config.type = type; return this; },
        addRange(range) { config.range = range; return this; },
        setOption(key, value) { config.options[key] = value; return this; },
        setPosition(row, column) {
          config.position.row = row;
          config.position.column = column;
          return this;
        },
        build() {
          const chart = {
            config,
            getContainerInfo() {
              return {
                getAnchorRow() { return config.position.row; },
                getAnchorColumn() { return config.position.column; }
              };
            }
          };
          builtCharts.push(chart);
          return chart;
        }
      };
    },
    insertChart(chart) { charts.push(chart); },
    removeChart(chart) {
      const index = charts.indexOf(chart);
      if (index >= 0) charts.splice(index, 1);
    },
    hideColumns() {}
  };
  const context = makeContext({
    SpreadsheetApp: { BorderStyle: { SOLID: 'SOLID' } },
    Charts: { ChartType: { PIE: 'PIE' } }
  });
  context.getPersonalCategories_ = () => [
    'Personal', 'Family', 'Other', 'Business', 'Studies',
    'Entertainment', 'Sleep', 'Older custom category'
  ];

  context.initializeDashboardProductivitySection_(dashboard);

  assert.equal(values.get('AL10'), 'productivity-analytics-v9');
  assert.equal(charts.length, 0);
  assert.equal(builtCharts.length, 0);
  assert.equal(values.get('AM1:AT1'), 'Productivity classification (selected period)');
  assert.equal(values.get('AM65:AR65'), 'Morning routine analysis (selected period)');
  assert.deepEqual(headers, [
    'Productive hours',
    'Unproductive hours',
    'Personal hours',
    'Total classified hours',
    'Untracked hours'
  ]);
  assert.equal(context.dashboardCategoryColor_('Business'), '#22C55E');
  assert.equal(context.dashboardCategoryColor_('Studies'), '#F28C28');
  assert.equal(context.dashboardCategoryColor_('Family'), '#2563EB');
  assert.equal(context.dashboardCategoryColor_('Personal'), '#9400D3');
  assert.equal(context.dashboardCategoryColor_('Entertainment'), '#E53935');
  assert.equal(context.dashboardCategoryColor_('Sleep'), '#D000A8');
  assert.equal(context.dashboardCategoryColor_('Morning Routine'), '#E6C229');
  assert.match(formulas.get('R12C33'), /"Business"/);
  assert.match(formulas.get('R12C34'), /"Entertainment"/);
  assert.match(formulas.get('R12C35'), /"Older custom category"/);
  assert.match(formulas.get('R12C37'), /N\(\$Z12\)/);
  assert.match(formulas.get('R3C40'), /"Business"/);
  assert.match(formulas.get('R3C41'), /\$AK\$55/);
  assert.match(formulas.get('R3C42'), /\$AG\$12:\$AG\$377/);
  assert.match(formulas.get('AM6:AT6'), /eligible days/);
  assert.match(formulas.get('AM67'), /'Sleep Log'!\$G\$2:\$G\$5000/);
  assert.match(formulas.get('AK55'), /'Sleep Log'!\$B\$2:\$B\$5000/);

  values.set('AL10', 'productivity-analytics-v4');
  context.initializeDashboardProductivitySection_(dashboard);
  assert.equal(values.get('AL10'), 'productivity-analytics-v9');
  assert.equal(charts.length, 0);

  values.set('AL10', 'productivity-analytics-v5');
  compactSectionContents = 'expected';
  context.initializeDashboardProductivitySection_(dashboard);
  assert.equal(values.get('AL10'), 'productivity-analytics-v9');

  values.set('AL10', 'productivity-analytics-v5');
  compactSectionContents = 'unexpected';
  assert.throws(
    () => context.initializeDashboardProductivitySection_(dashboard),
    /analytics columns contain existing data and were left unchanged/
  );

  compactSectionContents = 'empty';
  values.set('AL10', 'productivity-analytics-v8');
  targetContent = true;
  assert.throws(
    () => context.initializeDashboardProductivitySection_(dashboard),
    /analytics columns contain existing data and were left unchanged/
  );
}

{
  const context = makeContext();
  const values = new Map();
  const formulas = new Map();
  const dashboard = {
    getRange(first, second) {
      const key = typeof second === 'number' ? `R${first}C${second}` : first;
      return {
        getValue() { return values.get(key) ?? ''; },
        getValues() {
          if (key === 'Q1:W10') {
            return Array.from({ length: 10 }, () => Array(7).fill(''));
          }
          return [[]];
        },
        setValue(value) { values.set(key, value); return this; },
        setValues() { return this; },
        setFormula(formula) { formulas.set(key, formula); return this; },
        setFormulas() { return this; },
        merge() { return this; },
        breakApart() { return this; },
        clearContent() { return this; },
        clearFormat() { return this; },
        setBackground() { return this; },
        setFontColor() { return this; },
        setFontWeight() { return this; },
        setFontSize() { return this; },
        setHorizontalAlignment() { return this; },
        setVerticalAlignment() { return this; },
        setNumberFormat() { return this; },
        setWrap() { return this; }
      };
    },
    hideColumns() {}
  };

  context.initializeDashboardSleepSection_(dashboard);

  assert.equal(values.get('Q1:W1'), 'Sleep & productivity (selected period)');
  assert.equal(values.get('AF10'), 'sleep-productivity-v3');
  assert.match(formulas.get('Q3:R3'), /AVERAGE\(FILTER\('Sleep Log'!\$D\$2:\$D\$5000\/60/);
  assert.match(formulas.get('S3:T3'), /COUNTUNIQUE\(FILTER\('Sleep Log'/);
  assert.match(formulas.get('S3:T3'), /MAX\(FILTER\('Sleep Log'/);
  assert.match(formulas.get('U3:W3'), /MIN\(FILTER\('Sleep Log'/);
  assert.match(formulas.get('S5:T5'), /COUNTUNIQUE\(FILTER\('Sleep Log'/);
  assert.match(formulas.get('U5:W5'), /AVERAGE\(FILTER\(\$AK\$12:\$AK\$377/);
  assert.match(formulas.get('T8:V8'), /\$Q8/);
  assert.match(formulas.get('W8'), /COUNTIF\(\$AB\$12:\$AB\$377,\$Q8\)/);
}

{
  const context = makeContext();
  const dashboard = {
    getRange(range) {
      return {
        getValue() {
          return range === 'Q1' ? 'Existing user content' : '';
        },
        getValues() {
          return range === 'Q1:W10'
            ? [['Existing user content', '', '', '', '', '', '']]
            : [[]];
        }
      };
    }
  };

  assert.throws(
    () => context.initializeDashboardSleepSection_(dashboard),
    /Q1 analytics area contains existing data and was left unchanged/
  );
}

{
  const context = makeContext();
  const clearedRanges = [];
  const values = new Map([
    ['AF10', 'sleep-productivity-v3'],
    ['A45', 'Sleep & productivity (selected period)'],
    ['AM45', 'Sleep & productivity (selected period)'],
    ['AL10', 'productivity-analytics-v9'],
    ['A55', 'Productivity classification (selected period)'],
    ['A65', 'Morning routine analysis (selected period)']
  ]);
  const dashboard = {
    getRange(range) {
      return {
        getValue() { return values.get(range) ?? ''; },
        breakApart() { return this; },
        clearContent() { clearedRanges.push(range); return this; },
        clearFormat() { return this; }
      };
    }
  };

  context.clearLegacyDashboardAnalytics_(dashboard);

  assert.deepEqual(clearedRanges, ['A45:H53', 'AM45:AT53', 'A55:H6000']);
}

{
  const context = makeContext();
  const firstChart = {};
  const secondChart = {};
  const removedCharts = [];
  const spreadsheet = {
    getSheets() {
      return [
        {
          getCharts() { return [firstChart]; },
          removeChart(chart) { removedCharts.push(chart); }
        },
        {
          getCharts() { return [secondChart]; },
          removeChart(chart) { removedCharts.push(chart); }
        }
      ];
    }
  };

  const removedCount = context.removeSpreadsheetCharts_(spreadsheet);
  assert.equal(removedCount, 2);
  assert.deepEqual(removedCharts, [firstChart, secondChart]);
}

console.log('Sleep analytics tests passed.');
