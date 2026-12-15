const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const html = fs.readFileSync(
  path.join(__dirname, '..', 'PersonalTimeTrackerLegacyWeb.html'),
  'utf8'
);
const styleStart = html.indexOf('<style>');
const styleEnd = html.indexOf('</style>', styleStart);
const inlineScript = html.match(/<script>([\s\S]*?)<\/script>/);

assert.ok(styleStart >= 0 && styleEnd > styleStart);
assert.doesNotMatch(html.slice(styleStart, styleEnd), /togglePauseTracking/);
assert.ok(inlineScript);

const script = inlineScript[1].replace(/<\?=\s*webClientId\s*\?>/g, 'test-client-id');
assert.match(script, /async function togglePauseTracking\(\)/);
assert.match(script, /pauseButton\.addEventListener\('click', togglePauseTracking\)/);
new vm.Script(script);
