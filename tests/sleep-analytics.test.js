const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const script = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');

function makeContext(additionalContext = {}) {
  const context = {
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
    getLastRow() { return existingRow.length ? 2 : 1; },
    setColumnWidth() {},
    setColumnWidths() {},
    setFrozenRows() {},
    getOriginalData() { return originalRow; },
    getHeaderData() { return headerRow; }
  };
  return { sheet, writes };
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
    hideColumns() {}
  };
  const context = makeContext({
    SpreadsheetApp: { BorderStyle: { SOLID: 'SOLID' } }
  });
  context.getPersonalCategories_ = () => [
    'Personal', 'Family', 'Other', 'Business', 'Studies',
    'Entertainment', 'Sleep', 'Older custom category'
  ];

  context.initializeDashboardProductivitySection_(dashboard);

  assert.equal(values.get('AL10'), 'productivity-analytics-v1');
  assert.match(formulas.get('R12C33'), /"Business"/);
  assert.match(formulas.get('R12C34'), /"Entertainment"/);
  assert.match(formulas.get('R12C35'), /"Older custom category"/);
  assert.match(formulas.get('A87'), /'Sleep Log'!\$G\$2:\$G\$5000/);
  assert.match(formulas.get('AK75'), /'Sleep Log'!\$B\$2:\$B\$5000/);
}

console.log('Sleep analytics tests passed.');
