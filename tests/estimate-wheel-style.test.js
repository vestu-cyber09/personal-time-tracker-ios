const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
const wheelStart = source.indexOf('struct DurationWheel: UIViewRepresentable');
const wheelEnd = source.indexOf('private func cancelRecentSessionSelection()', wheelStart);
const wheel = source.slice(wheelStart, wheelEnd);

assert.ok(wheelStart >= 0);
assert.match(wheel, /func numberOfComponents\(in pickerView: UIPickerView\) -> Int \{\s*3\s*\}/);
assert.match(wheel, /makeUIView\(context: Context\) -> WheelContainer/);
assert.match(wheel, /let values = \[selectedHours, selectedMinutes, selectedSeconds\]/);
assert.match(wheel, /let boundedTotal = min\(maximumDurationSeconds, selectedTotal\)/);
assert.match(wheel, /case 0:[\s\S]*\?\? 23\) \+ 1/);
assert.match(wheel, /case 1:[\s\S]*return 60/);
assert.match(wheel, /case 2:[\s\S]*return 60/);
assert.match(wheel, /default:\s*return 1/);
assert.match(
  wheel,
  /width < 360 \? \[0\.35, 0\.30, 0\.35\] : \[0\.35, 0\.30, 0\.35\]/
);
assert.match(
  wheel,
  /width < 360 \? \[0\.17, 0\.13, 0\.13\] : \[0\.20, 0\.12, 0\.12\]/
);
assert.match(wheel, /private let unitLabels = \["hr", "min", "sec"\]/);
assert.match(wheel, /label\.isUserInteractionEnabled = false/);
assert.match(wheel, /addSubview\(pickerView\)\s*unitLabels\.forEach\s*\{\s*addSubview\(\$0\)\s*\}/);
assert.match(wheel, /numberLabel\.accessibilityLabel = .+unit/);
assert.match(wheel, /fontSize: selected \? \(isCompact \? 21 : 22\)/);
assert.match(wheel, /numberLabel\.minimumScaleFactor = 0\.8/);
assert.match(wheel, /picker\.reloadAllComponents\(\)/);
const didSelectRowStart = wheel.indexOf('didSelectRow row: Int');
assert.notEqual(didSelectRowStart, -1);
const didSelectRow = wheel.slice(didSelectRowStart);
assert.match(didSelectRow, /pickerView\.reloadComponent\(1\)/);
assert.match(didSelectRow, /pickerView\.reloadComponent\(2\)/);
assert.doesNotMatch(didSelectRow, /pickerView\.reloadAllComponents\(\)/);
assert.match(wheel, /viewForRow row: Int/);
assert.match(wheel, /private final class WheelRowView: UIView/);
assert.match(wheel, /private static func unitPositions/);
assert.match(wheel, /numberLabel\.textAlignment = \.center/);
assert.doesNotMatch(wheel, /if row == 24/);
assert.match(
  source,
  /private var maximumEstimateDurationSeconds: Int \{\s*23 \* 3_600 \+ 59 \* 60 \+ 59\s*\}/
);
assert.match(source, /duration > 0 && duration <= maximumEstimateDurationSeconds/);
assert.match(source, /private func setEstimateComponents\(from duration: Int\)/);
assert.match(source, /min\(max\(duration, 0\), maximumEstimateDurationSeconds\)/);
const componentProportions = wheel.match(
  /private static func componentProportions[\s\S]*?width < 360 \? \[([^\]]+)\] : \[([^\]]+)\]/
);
assert.ok(componentProportions);
for (const proportions of componentProportions.slice(1)) {
  const total = proportions.split(',').reduce((sum, value) => sum + Number(value), 0);
  assert.ok(Math.abs(total - 1) < 0.001);
}
assert.match(source, /Label\("Notification sound", systemImage: "bell"\)/);
assert.match(source, /Text\("Set Estimate"\)/);
assert.match(source, /Text\("Clear"\)/);

console.log('Estimate duration wheel styling tests passed.');
