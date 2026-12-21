const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);
const timerTabStart = source.indexOf('private var timerTab: some View');
const categoryRowStart = source.indexOf('private var categoryPickerRow:', timerTabStart);
const timerTabSource = source.slice(timerTabStart, categoryRowStart);

assert.ok(timerTabStart >= 0);
assert.ok(categoryRowStart > timerTabStart);
assert.match(timerTabSource, /\.scrollDismissesKeyboard\(\.interactively\)/);
assert.match(
  timerTabSource,
  /\.background\s*\{\s*Color\.clear[\s\S]*?\.onTapGesture\(perform: dismissSessionInputKeyboard\)/
);
assert.match(
  source,
  /\.simultaneousGesture\(\s*SpatialTapGesture\(\)\.onEnded \{ value in\s*if value\.location\.y < 250 \{\s*dismissSessionInputKeyboard\(\)/
);
assert.match(source, /\.focused\(\$isActivityFieldFocused\)/);
assert.match(source, /\.focused\(\$isDetailsFieldFocused\)/);
assert.match(
  source,
  /private func dismissSessionInputKeyboard\(\)\s*\{\s*isActivityFieldFocused = false\s*isDetailsFieldFocused = false\s*\}/
);

console.log('Session input keyboard dismissal tests passed.');
