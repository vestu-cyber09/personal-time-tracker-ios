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
assert.match(wheel, /func numberOfComponents\(in pickerView: UIPickerView\) -> Int \{\s*8\s*\}/);
assert.match(wheel, /makeUIView\(context: Context\) -> UIPickerView/);
assert.match(
  wheel,
  /let values = \[\s*selectedHours, 0, 0,\s*selectedMinutes, 0, 0,\s*selectedSeconds, 0\s*\]/
);
assert.match(wheel, /let boundedTotal = min\(maximumDurationSeconds, selectedTotal\)/);
assert.match(wheel, /numberOfComponents[\s\S]*?\n\s*8/);
assert.match(wheel, /case 0:[\s\S]*\?\? 23\) \+ 1/);
assert.match(wheel, /case 3:[\s\S]*return 60/);
assert.match(wheel, /case 6:[\s\S]*return 60/);
assert.match(wheel, /default:\s*return 1/);
assert.match(wheel, /title = "\\u\{00a0\}hours"/);
assert.match(wheel, /title = "\\u\{00a0\}min"/);
assert.match(wheel, /title = "\\u\{00a0\}sec"/);
assert.match(
  wheel,
  /if width < 360 \{\s*return \[0\.17, 0\.16, 0\.04, 0\.13, 0\.11, 0\.04, 0\.13, 0\.22\]/
);
assert.match(
  wheel,
  /return \[0\.20, 0\.12, 0\.05, 0\.12, 0\.10, 0\.05, 0\.12, 0\.24\]/
);
assert.match(wheel, /label\.textAlignment = isUnitComponent \? \.left/);
assert.match(wheel, /fontSize = isCompact \? 16 : 17/);
assert.match(wheel, /fontSize = isCompact \? 21 : 22/);
assert.match(wheel, /label\.minimumScaleFactor = 0\.8/);
assert.match(wheel, /picker\.reloadAllComponents\(\)/);
const didSelectRowStart = wheel.indexOf('didSelectRow row: Int');
assert.notEqual(didSelectRowStart, -1);
const didSelectRow = wheel.slice(didSelectRowStart);
assert.match(didSelectRow, /pickerView\.reloadComponent\(3\)/);
assert.match(didSelectRow, /pickerView\.reloadComponent\(6\)/);
assert.doesNotMatch(didSelectRow, /pickerView\.reloadAllComponents\(\)/);
assert.match(wheel, /viewForRow row: Int/);
assert.match(wheel, /label\.transform = isUnitComponent[\s\S]*translationX: 0, y: 2/);
assert.doesNotMatch(wheel, /if row == 24/);
assert.match(
  source,
  /private var maximumEstimateDurationSeconds: Int \{\s*23 \* 3_600 \+ 59 \* 60 \+ 59\s*\}/
);
assert.match(source, /duration > 0 && duration <= maximumEstimateDurationSeconds/);
assert.match(source, /private func setEstimateComponents\(from duration: Int\)/);
assert.match(source, /min\(max\(duration, 0\), maximumEstimateDurationSeconds\)/);
const proportionSets = [...wheel.matchAll(/return \[([^\]]+)\]/g)];
assert.equal(proportionSets.length, 2);
for (const [, proportions] of proportionSets) {
  const total = proportions.split(',').reduce((sum, value) => sum + Number(value), 0);
  assert.ok(Math.abs(total - 1) < 0.001);
}
assert.match(source, /Label\("Notification sound", systemImage: "bell"\)/);
assert.match(source, /Text\("Set Estimate"\)/);
assert.match(source, /Text\("Clear"\)/);

console.log('Estimate duration wheel styling tests passed.');
