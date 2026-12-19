const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

const modeButtonStart = source.indexOf('private func modeButton(');
const modeButtonEnd = source.indexOf('private var estimateDurationLabel:', modeButtonStart);
const modeButtonSource = source.slice(modeButtonStart, modeButtonEnd);

assert.ok(modeButtonStart >= 0);
assert.ok(modeButtonEnd > modeButtonStart);
assert.doesNotMatch(modeButtonSource, /TimerModeIcon\(mode: mode\)/);
assert.match(source, /Text\(title\)[\s\S]*?frame\(maxWidth: \.infinity, minHeight: 44\)/);
assert.doesNotMatch(source, /Image\(systemName: mode == \.stopwatch/);

console.log('Mode pill widget icon tests passed.');
