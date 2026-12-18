const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'Shared', 'TimerModeIcon.swift'),
  'utf8'
);
const project = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'project.yml'),
  'utf8'
);

assert.match(source, /struct TimerModeIcon: View/);
assert.match(source, /glyph\.offset\(x: -0\.35\)/);
assert.match(source, /glyph\.offset\(x: 0\.35\)/);
assert.match(source, /glyph\.offset\(y: -0\.35\)/);
assert.match(source, /glyph\.offset\(y: 0\.35\)/);
assert.match(source, /scaleEffect\(mode == \.timer \? 0\.9 \* 1\.15 : 0\.9\)/);
assert.match(project, /Shared\/TimerModeIcon\.swift/);
assert.match(project, /Widget\/Assets\.xcassets/);

console.log('Timer mode icon tests passed.');
