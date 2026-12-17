const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'Shared', 'TimerControlIntents.swift'),
  'utf8'
);
const enumSource = source
  .split('enum TimerAlarmStyle')[1]
  .split('var id:')[0];
const cases = [...enumSource.matchAll(/^    case (\w+)$/gm)].map(
  (match) => match[1]
);

assert.equal(cases.length, 30);
assert.equal(cases.includes('soft'), false);
assert.equal(cases.includes('sea'), false);
assert.equal(cases.includes('siren'), false);
assert.match(source, /case \.softTwo:\s*return "Soft"/);
assert.match(source, /case \.seaTwo:\s*return "Sea"/);
assert.match(source, /case \.sirenTwo:\s*return "Siren"/);
assert.match(source, /static let deletedAlarmStylesKey/);
assert.match(source, /static func removeStyle/);
assert.match(source, /case \.crystal:\s*return "Crystal"/);
assert.match(source, /case \.dawn:\s*return "Dawn"/);
assert.match(source, /case \.tempo:\s*return "Tempo"/);
const orderedStyles = source
  .split('static var orderedStyles')[1]
  .split('static func saveStyleOrder')[0];
assert.match(
  orderedStyles,
  /let remaining = availableStyles\.filter \{ seen\.insert\(\$0\)\.inserted \}/
);

console.log('Alarm style ordering, selection, and deletion tests passed.');
