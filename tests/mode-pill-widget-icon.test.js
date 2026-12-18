const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.match(source, /TimerModeIcon\(mode: mode\)/);
assert.match(source, /Text\(title\)[\s\S]*?frame\(maxWidth: \.infinity, minHeight: 44\)/);
assert.doesNotMatch(source, /Image\(systemName: mode == \.stopwatch/);

console.log('Mode pill widget icon tests passed.');
