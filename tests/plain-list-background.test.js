const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'App', 'TimerView.swift'),
  'utf8'
);

assert.equal((source.match(/\.listStyle\(\.plain\)/g) || []).length, 2);
assert.doesNotMatch(source, /\.listStyle\(\.insetGrouped\)/);

console.log('Plain list background tests passed.');
