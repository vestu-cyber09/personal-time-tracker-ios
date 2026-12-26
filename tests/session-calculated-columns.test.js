const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const script = fs.readFileSync(path.join(__dirname, '..', 'Code.gs'), 'utf8');
const context = {};
vm.createContext(context);
vm.runInContext(script, context);

assert.deepEqual(
  JSON.parse(vm.runInContext('JSON.stringify(SESSION_HEADERS.slice(10, 15))', context)),
  [
    'Total Elapsed Minutes',
    'Tracked Time from Segments (Minutes)',
    'Other Activities During Pauses (Minutes)',
    'Interruption Minutes',
    'Over/Under Estimate (Minutes)'
  ]
);
assert.equal(vm.runInContext('SESSION_HEADERS[15]', context), 'Task ID');
assert.equal(vm.runInContext('SESSION_HEADERS[20]', context), 'Interruption Override in Seconds');
assert.equal(vm.runInContext('SESSION_HEADERS[21]', context), 'Status');

const writtenRanges = [];
const formulasByRow = new Map();
const statusFormulaCalls = [];
context.writeSessionStatusFormulas_ = (sheet, firstRow, rowCount) => {
  statusFormulaCalls.push({ sheet, firstRow, rowCount });
};
const sheet = {
  getRange(row, column, rowCount, columnCount) {
    return {
      getFormulas() {
        return Array.from({ length: rowCount }, (_, index) =>
          formulasByRow.get(row + index) || Array(columnCount).fill('')
        );
      },
      setFormulas(formulas) {
        writtenRanges.push({ row, column, rowCount, columnCount, formulas });
        formulas.forEach((formulaRow, index) => {
          formulasByRow.set(row + index, formulaRow.slice());
        });
        return this;
      },
      setNumberFormat(format) {
        writtenRanges[writtenRanges.length - 1].numberFormat = format;
        return this;
      }
    };
  }
};

context.writeSessionCalculatedFormulas_(sheet, 4, 2);

assert.deepEqual(
  statusFormulaCalls[0],
  { sheet, firstRow: 4, rowCount: 2 },
  'status formulas are refreshed with the session metrics'
);
assert.equal(writtenRanges.length, 1);
assert.equal(writtenRanges[0].row, 4);
assert.equal(writtenRanges[0].column, 11);
assert.equal(writtenRanges[0].rowCount, 2);
assert.equal(writtenRanges[0].columnCount, 5);
assert.equal(writtenRanges[0].numberFormat, '0.00');

const [elapsed, trackedTime, otherActivity, interruption, estimateVariance] =
  writtenRanges[0].formulas[0];
assert.match(elapsed, /IF\(\$E4="",NOW\(\),\$E4\)/);
assert.match(elapsed, /MAX\(0,/);
assert.match(trackedTime, /'Session Segments'!\$A\$2:\$A\$5000=\$A4/);
assert.match(otherActivity, /'Session Segments'!\$A\$2:\$A\$5000<>\$A4/);
assert.match(otherActivity, /'Session Segments'!\$C\$2:\$C\$5000/);
assert.match(trackedTime, /IF\(\$U4<>"",MAX\(0,\$K4-\$U4\/60-\$M4\)/);
assert.match(otherActivity, /IF\(\$U4<>"",MIN\(MAX\(0,\$K4-\$U4\/60\)/);
assert.match(interruption, /\$K4-\$L4-\$M4/);
assert.match(interruption, /IF\(\$U4<>"",\$U4\/60,/);
assert.match(estimateVariance, /\$L4/);
assert.match(estimateVariance, /\$J4\/60/);
assert.match(estimateVariance, /N\(\$H4\)/);
assert.match(writtenRanges[0].formulas[1][0], /\$E5/);

context.writeSessionCalculatedFormulas_(sheet, 4, 2);
assert.equal(writtenRanges.length, 1, 'unchanged rows are not rewritten');

formulasByRow.delete(5);
context.writeSessionCalculatedFormulas_(sheet, 4, 2);
assert.equal(writtenRanges.length, 2);
assert.equal(writtenRanges[1].row, 5);
assert.equal(writtenRanges[1].rowCount, 1, 'only a row missing formulas is repaired');

context.writeSessionCalculatedFormulas_(sheet, 4, 0);
assert.equal(writtenRanges.length, 2);

console.log('Session calculated columns tests passed.');
