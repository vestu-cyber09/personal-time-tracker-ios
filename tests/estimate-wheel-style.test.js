const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
const wheelStart = source.indexOf('private struct DurationWheel: UIViewRepresentable');
const wheelEnd = source.indexOf('private func cancelRecentSessionSelection()', wheelStart);
const wheel = source.slice(wheelStart, wheelEnd);

assert.ok(wheelStart >= 0);
assert.match(wheel, /func numberOfComponents\(in pickerView: UIPickerView\) -> Int \{\s*3\s*\}/);
assert.match(wheel, /case 0:\s*return 25\s*case 1, 2:\s*return 60/s);
assert.match(wheel, /unit = row == 1 \? "hour" : "hours"/);
assert.match(wheel, /unit = "min"/);
assert.match(wheel, /unit = "sec"/);
assert.match(wheel, /unitLabel\.alpha = isSelected \? 1 : 0/);
assert.match(wheel, /ofSize: isSelected \? 21 : 20/);
assert.match(wheel, /weight: isSelected \? \.semibold : \.regular/);
assert.match(wheel, /if row == 24[\s\S]*parent\.minutes = 0[\s\S]*parent\.seconds = 0/);

console.log('Estimate duration wheel styling tests passed.');
