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
            result.push(Array.from({ length: columnCount }, (_, columnIndex) => {
              return (existingRow[column - 1 + columnIndex] ?? '');
            }));
          }
          return result;
        },
        getValue() {
          return existingRow[column - 1] ?? '';
        },
        setValues(values) {
          writes.push({ row, column, values });
          if (row === 1) {
            values[0].forEach((value, index) => {
              headerRow[column - 1 + index] = value;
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
    getLastRow() { return existingRow.length ? 2 : 1; },
    setColumnWidth() {},
    setColumnWidths() {},
    setFrozenRows() {},
    getOriginalData() { return originalRow; },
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
    writes.map(write => JSON.parse(JSON.stringify(write.values[0]))),
    [[
      'Sleep Session ID',
      'First Productive Activity',
      'Morning Routine Elapsed in Minutes',
      'Morning Routine Activities in Minutes',
      'Morning Entertainment in Minutes',
      'Productive Time on Wake-up Date in Minutes'
    ]]
  );
  assert.deepEqual(sheet.getOriginalData(), legacyRow);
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
  const formulas = new Map();
  const values = new Map();
  const headers = [];
  const charts = [];
  const builtCharts = [];
  const dashboard = {
    getRange(first, second, _rowCount, _columnCount) {
      const key = typeof second === 'number' ? `R${first}C${second}` : first;
      return {
        getValue() { return values.get(key) ?? ''; },
        getValues() {
          if (key === 'AG11:AJ11') {
            return [headers.slice()];
          }
          if (key === 'AG10:AL377') {
            return Array.from({ length: 368 }, () => Array(6).fill(''));
          }
          return [[]];
        },
        setValue(value) { values.set(key, value); return this; },
        setValues(rows) {
          if (key === 'AG11:AJ11') {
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
        setBackground() { return this; },
        setFontWeight() { return this; },
        setFontColor() { return this; },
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

  assert.equal(values.get('AL10'), 'productivity-analytics-v4');
  assert.equal(charts.length, 1);
  assert.equal(charts[0].getContainerInfo().getAnchorRow(), 76);
  assert.equal(charts[0].getContainerInfo().getAnchorColumn(), 7);
  assert.deepEqual(
    Array.from(builtCharts[0].config.options.colors),
    ['#33b86e', '#fa8c33', '#8b949e']
  );
  assert.equal(context.dashboardCategoryColor_('Business'), '#33b86e');
  assert.equal(context.dashboardCategoryColor_('Studies'), '#339eed');
  assert.match(formulas.get('R12C33'), /"Business"/);
  assert.match(formulas.get('R12C34'), /"Entertainment"/);
  assert.match(formulas.get('R12C35'), /"Older custom category"/);
  assert.match(formulas.get('A87'), /'Sleep Log'!\$G\$2:\$G\$5000/);
  assert.match(formulas.get('AK75'), /'Sleep Log'!\$B\$2:\$B\$5000/);

  values.set('AL10', 'productivity-analytics-v3');
  context.initializeDashboardProductivitySection_(dashboard);
  assert.equal(values.get('AL10'), 'productivity-analytics-v4');
  assert.equal(charts.length, 1);

  charts.splice(0, charts.length, {
    getContainerInfo() {
      return {
        getAnchorRow() { return 75; },
        getAnchorColumn() { return 7; }
      };
    }
  });
  values.set('AL10', 'productivity-analytics-v3');
  context.initializeDashboardProductivitySection_(dashboard);
  assert.equal(values.get('AL10'), 'productivity-analytics-v4');
  assert.equal(charts.length, 1);
  assert.equal(charts[0].getContainerInfo().getAnchorRow(), 76);
}

{
  const charts = [];
  const context = makeContext({
    Charts: {
      ChartType: { COLUMN: 'COLUMN' },
      ChartHiddenDimensionStrategy: { SHOW_BOTH: 'SHOW_BOTH' }
    }
  });
  const sheet = {
    getCharts() { return charts.slice(); },
    getRange(range) { return range; },
    newChart() {
      const config = { options: {}, ranges: [] };
      return {
        setChartType(type) { config.type = type; return this; },
        addRange(range) { config.ranges.push(range); return this; },
        setHiddenDimensionStrategy(strategy) { config.strategy = strategy; return this; },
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
    insertChart(chart) { charts.push(chart); }
  };

  context.ensureSleepHistoryChart_(sheet);
  context.ensureSleepHistoryChart_(sheet);
  assert.equal(charts.length, 1);
  assert.deepEqual(charts[0].config.ranges, ['A1:A5000', 'D1:D5000']);
  assert.equal(charts[0].config.options.title, 'Sleep duration history');
}

console.log('Sleep analytics tests passed.');
