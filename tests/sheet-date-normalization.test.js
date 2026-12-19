const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const source = [
  fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8'),
  fs.readFileSync(path.join(__dirname, '..', 'Sync.gs'), 'utf8')
].join('\n');
const context = {
  Utilities: {
    parseDate(value, timeZone, format) {
      assert.equal(timeZone, 'Asia/Kolkata');
      if (format === 'yyyy-MM-dd') {
        return new Date(`${value}T00:00:00+05:30`);
      }
      assert.equal(format, 'yyyy-MM-dd HH:mm');
      return new Date(`${value.replace(' ', 'T')}:00+05:30`);
    }
  }
};
vm.createContext(context);
vm.runInContext(source, context);

function createSheet(values) {
  const writtenRanges = [];
  return {
    get writtenRanges() { return writtenRanges; },
    get values() { return values; },
    getRange(row, column, rowCount, columnCount) {
      assert.equal(columnCount, 1);
      return {
        getValues() {
          return values.slice(row - 2, row - 2 + rowCount);
        },
        setValues(updated) {
          writtenRanges.push({ row, rowCount, updated });
          updated.forEach((value, index) => {
            values[row - 2 + index] = value;
          });
        }
      };
    }
  };
}

{
  const existingDate = new Date('2026-12-16T10:00:00.000Z');
  const sheet = createSheet([
    ['2026-12-16T17:35:44.966Z'],
    [''],
    [existingDate]
  ]);
  context.normalizeDateColumn_(sheet, 4, 4, 'session start time', false);

  assert.equal(sheet.writtenRanges.length, 1);
  assert.equal(sheet.writtenRanges[0].row, 2);
  assert.equal(sheet.writtenRanges[0].rowCount, 1);
  assert.equal(
    sheet.writtenRanges[0].updated[0][0].toISOString(),
    '2026-12-16T17:35:44.966Z'
  );
  assert.equal(sheet.values[2][0], existingDate, 'unchanged date cells are not rewritten');
}

{
  const sheet = createSheet([
    ['2026-12-16'],
    ['']
  ]);
  context.normalizeDateColumn_(sheet, 7, 3, 'session date', true);

  assert.equal(sheet.writtenRanges.length, 1);
  assert.equal(sheet.writtenRanges[0].rowCount, 1);
  assert.equal(
    sheet.writtenRanges[0].updated[0][0].toISOString(),
    '2026-12-15T18:30:00.000Z'
  );
}

{
  const sheet = createSheet([
    ['2026-12-11 23:30'],
    ['']
  ]);
  context.normalizeDateColumn_(sheet, 2, 3, 'sleep start time', false);

  assert.equal(sheet.writtenRanges.length, 1);
  assert.equal(sheet.writtenRanges[0].rowCount, 1);
  assert.equal(
    sheet.writtenRanges[0].updated[0][0].toISOString(),
    '2026-12-11T18:00:00.000Z'
  );
}

{
  const sheet = createSheet([['not a date']]);
  assert.throws(
    () => context.normalizeDateColumn_(sheet, 4, 2, 'session start time', false),
    /session start time in row 2 is invalid/
  );
}

assert.match(source, /normalizeDateColumn_\(sheet, 4, lastRow, 'session start time', false\)/);
assert.match(source, /normalizeDateColumn_\(sheet, 5, lastRow, 'session end time', false\)/);
assert.match(source, /normalizeDateColumn_\(sheet, 7, lastRow, 'session date', true\)/);
assert.match(source, /normalizeDateColumn_\(sheet, 3, lastRow, 'segment start time', false\)/);
assert.match(source, /normalizeDateColumn_\(sheet, 4, lastRow, 'segment end time', false\)/);
assert.match(source, /normalizeDateColumn_\(sheet, 1, lastRow, 'sleep wake-up date', true\)/);

const metricSheet = {
  getRange() {
    return {
      getValues() {
        return [
          [12, '', '#VALUE!', null, '#REF!'],
          ['#DIV/0!', 2, '#N/A', 0, '']
        ];
      }
    };
  }
};
assert.equal(context.metricFormulaErrorCount_(metricSheet, 2, 2, 11, 5), 4);

console.log('Google Sheets date normalization tests passed.');
