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
  /componentProportions\(for width: CGFloat\) -> \[CGFloat\] \{\s*\[1\.0 \/ 3, 1\.0 \/ 3, 1\.0 \/ 3\]/
);
assert.match(
  wheel,
  /let numberWidth = min\(36, width \/ 3 \* 0\.34\)/
);
assert.match(wheel, /guard width > 0 else \{ return \[0, 0, 0\] \}/);
assert.match(wheel, /let unitWidth = min\(46, width \/ 3 \* 0\.42\)/);
assert.match(wheel, /private static func numberPositions\(for width: CGFloat\) -> \[CGFloat\]/);
assert.match(wheel, /private static let units = \["hr", "min", "sec"\]/);
assert.match(wheel, /private let unitLabels = DurationWheel\.units\.map/);
assert.match(wheel, /label\.isUserInteractionEnabled = false/);
assert.match(wheel, /addSubview\(pickerView\)\s*unitLabels\.forEach\s*\{\s*addSubview\(\$0\)\s*\}/);
assert.match(wheel, /numberLabel\.accessibilityLabel = .+unit/);
assert.match(wheel, /fontSize: selected \? \(isCompact \? 21 : 22\)/);
assert.match(wheel, /numberLabel\.minimumScaleFactor = 0\.8/);
assert.match(wheel, /numberLabel\.textAlignment = \.center/);
assert.match(wheel, /UIFont\.monospacedDigitSystemFont/);
assert.match(wheel, /numberLabel\.textColor = selected \? \.label : \.secondaryLabel/);
assert.match(wheel, /let unit = DurationWheel\.units\[component\]/);
assert.match(wheel, /numberX: DurationWheel\.numberPositions\(for: width\)\[component\]/);
assert.match(wheel, /x: numberX/);
assert.match(wheel, /x: positions\[index\]/);
assert.doesNotMatch(wheel, /bounds\.width \* positions\[index\]/);
assert.doesNotMatch(wheel, /"hours?"/);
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
  /private static func componentProportions\(for width: CGFloat\) -> \[CGFloat\] \{\s*\[([^\]]+)\]/
);
assert.ok(componentProportions);
const proportions = componentProportions[1].split(',').map(value => value.trim());
assert.equal(proportions.length, 3);
assert.ok(proportions.every(value => value === '1.0 / 3'));
assert.match(source, /Label\("Notification sound", systemImage: "bell"\)/);
assert.match(source, /Text\("Set Estimate"\)/);
assert.match(source, /Text\("Clear"\)/);

console.log('Estimate duration wheel styling tests passed.');
