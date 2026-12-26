const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const source = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');
const context = {};
vm.createContext(context);
vm.runInContext(source, context);

const rows = [];
const formulaWrites = [];
const sheet = {
  getRange(row, column, rowCount, columnCount) {
    const range = {
      getValues() {
        return Array.from({ length: rowCount }, (_, rowIndex) =>
          Array.from({ length: columnCount }, (_, columnIndex) =>
            rows[row - 1 + rowIndex]?.[column - 1 + columnIndex] ?? ''
          )
        );
      },
      getFormulas() {
        return Array.from({ length: rowCount }, (_, rowIndex) =>
          Array.from({ length: columnCount }, (_, columnIndex) =>
            rows[row - 1 + rowIndex]?.[column - 1 + columnIndex]?.formula ?? ''
          )
        );
      },
      setValues(values) {
        values.forEach((valueRow, rowIndex) => {
          rows[row - 1 + rowIndex] ??= [];
          valueRow.forEach((value, columnIndex) => {
            rows[row - 1 + rowIndex][column - 1 + columnIndex] = value;
          });
        });
        return range;
      },
      setFormulas(formulas) {
        formulaWrites.push(formulas);
        formulas.forEach((formulaRow, rowIndex) => {
          rows[row - 1 + rowIndex] ??= [];
          formulaRow.forEach((formula, columnIndex) => {
            rows[row - 1 + rowIndex][column - 1 + columnIndex] = { formula };
          });
        });
        return range;
      },
      setFontWeight() { return range; },
      setBackground() { return range; },
      setNumberFormat() { return range; }
    };
    return range;
  },
  getLastRow() {
    return rows.reduce((last, row, index) =>
      row.some(value => value !== '' && value !== null) ? index + 1 : last, 0
    );
  },
  setColumnWidths() {}
};
let createdSheetName = null;
const spreadsheet = {
  getSheetByName(name) {
    return name === createdSheetName ? sheet : null;
  },
  insertSheet(name) {
    createdSheetName = name;
    return sheet;
  }
};

context.ensureTaskSummarySheet_(spreadsheet);

assert.equal(createdSheetName, 'Task Summary');
assert.deepEqual(
  rows[0],
  [
    'Task ID',
    'Total Estimated Work (Minutes)',
    'Actual Work (Minutes)',
    'Interruption (Minutes)',
    'Total Duration (Minutes)',
    'Over/Under Estimate (Minutes)'
  ]
);
assert.equal(formulaWrites.length, 1);
const [taskIds, estimated, actual, interruption, total, difference] = formulaWrites[0][0];
assert.match(taskIds, /SORT\(UNIQUE\(FILTER\('Sessions'!\$P\$2:\$P\$5000/);
assert.match(estimated, /SUMIF\('Sessions'!\$P\$2:\$P\$5000,\$A\$2:\$A\$5000,'Sessions'!\$J\$2:\$J\$5000\)/);
assert.match(actual, /'Sessions'!\$L\$2:\$L\$5000/);
assert.match(interruption, /'Sessions'!\$N\$2:\$N\$5000/);
assert.match(total, /'Sessions'!\$K\$2:\$K\$5000/);
assert.match(difference, /'Sessions'!\$O\$2:\$O\$5000/);

context.ensureTaskSummarySheet_(spreadsheet);
assert.equal(formulaWrites.length, 1, 'existing summary formulas are not rewritten');

const statusWrites = [];
const statusRows = new Map();
const statusSheet = {
  getRange(row, column, rowCount) {
    return {
      getFormulas() {
        return Array.from({ length: rowCount }, (_, index) => [
          statusRows.get(row + index) || ''
        ]);
      },
      setFormulas(formulas) {
        statusWrites.push({ row, column, formulas });
        formulas.forEach((formulaRow, index) => {
          statusRows.set(row + index, formulaRow[0]);
        });
      }
    };
  }
};

context.writeSessionStatusFormulas_(statusSheet, 2, 2);
assert.equal(statusWrites.length, 1);
assert.equal(statusWrites[0].column, 22);
assert.match(statusWrites[0].formulas[0][0], /"Completed"/);
assert.match(statusWrites[0].formulas[0][0], /"Active"/);
assert.match(statusWrites[0].formulas[0][0], /"Paused"/);
assert.match(statusWrites[0].formulas[0][0], /MAXIFS/);
assert.match(statusWrites[0].formulas[1][0], /\$E3/);
context.writeSessionStatusFormulas_(statusSheet, 2, 2);
assert.equal(statusWrites.length, 1, 'unchanged status formulas are not rewritten');

console.log('Task summary sheet tests passed.');
