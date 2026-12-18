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
assert.match(wheel, /private static let cycleCount = 1_000/);
assert.match(wheel, /private static let rowsPerCycle = \[25, 60, 60\]/);
assert.match(wheel, /parent\.rowsInCycle\(for: component\) \* DurationWheel\.cycleCount/);
assert.match(wheel, /row % parent\.rowsInCycle\(for: component\)/);
assert.match(wheel, /near: force \? nil : selectedRow/);
assert.match(wheel, /unitLabel\.alpha = 0/);
assert.match(wheel, /private let unitLabels = \(0\.\.<3\)\.map \{ _ in UILabel\(\) \}/);
assert.match(wheel, /label\.frame = CGRect\([\s\S]*y: \(bounds\.height - labelHeight\) \/ 2/);
assert.match(wheel, /rowHeightForComponent[\s\S]*?\n\s*40/);
assert.match(wheel, /private let pickerFadeMask = CAGradientLayer\(\)/);
assert.match(wheel, /pickerFadeMask\.locations = \[0, 0\.18, 0\.82, 1\]/);
assert.match(wheel, /pickerView\.layer\.mask = pickerFadeMask/);
assert.match(wheel, /private let unitWidths: \[CGFloat\] = \[52, 34, 32\]/);
assert.doesNotMatch(wheel, /\.reloadComponent\(/);
assert.match(wheel, /ofSize: isSelectedRow \? 21 : 20/);
assert.match(wheel, /weight: isSelectedRow \? \.semibold : \.regular/);
assert.match(wheel, /if value == 24[\s\S]*parent\.minutes = 0[\s\S]*parent\.seconds = 0/);

console.log('Estimate duration wheel styling tests passed.');
