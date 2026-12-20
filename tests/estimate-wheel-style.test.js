const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
const wheelStart = source.indexOf('fileprivate struct DurationWheel: UIViewRepresentable');
const wheelEnd = source.indexOf('private func cancelRecentSessionSelection()', wheelStart);
const wheel = source.slice(wheelStart, wheelEnd);

assert.ok(wheelStart >= 0);
assert.match(wheel, /func numberOfComponents\(in pickerView: UIPickerView\) -> Int \{\s*8\s*\}/);
assert.match(wheel, /makeUIView\(context: Context\) -> UIPickerView/);
assert.match(wheel, /let values = \[hours, 0, 0, minutes, 0, 0, seconds, 0\]/);
assert.match(wheel, /numberOfComponents[\s\S]*?\n\s*8/);
assert.match(wheel, /case 0:[\s\S]*return 25/);
assert.match(wheel, /case 3, 6:[\s\S]*return 60/);
assert.match(wheel, /case 1:[\s\S]*title = "hr"/);
assert.match(wheel, /case 4:[\s\S]*title = "min"/);
assert.match(wheel, /case 7:[\s\S]*title = "sec"/);
assert.match(wheel, /case 2, 5:[\s\S]*return NSAttributedString\(string: ""\)/);
assert.match(
  wheel,
  /let proportions: \[CGFloat\] = \[\s*0\.12, 0\.08, 0\.20,\s*0\.12, 0\.08, 0\.20,\s*0\.12, 0\.08\s*\]/
);
assert.match(wheel, /ofSize: isUnitComponent \? 16 : \(selected \? 21 : 20\)/);
assert.match(wheel, /weight: isUnitComponent \? \.regular :/);
assert.match(wheel, /\.reloadComponent\(/);
assert.match(wheel, /ofSize: isUnitComponent \? 16 : \(selected \? 21 : 20\)/);
assert.match(wheel, /weight: isUnitComponent \? \.regular :/);
assert.match(
  wheel,
  /if row == 24[\s\S]*parent\.minutes = 0[\s\S]*parent\.seconds = 0[\s\S]*inComponent: 3[\s\S]*inComponent: 6/
);

console.log('Estimate duration wheel styling tests passed.');
