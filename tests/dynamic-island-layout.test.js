const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const source = fs.readFileSync(
  path.join(__dirname, '..', 'ios', 'Widget', 'TimeTrackerLiveActivity.swift'),
  'utf8'
);

assert.match(source, /compactLeading: \{\s*compactAppIcon\(\)/);
assert.match(source, /minimal: \{\s*compactAppIcon\(\)/);
assert.match(source, /private func compactAppIcon\(\) -> some View \{[\s\S]*?Image\("TruthLogo"\)/);
assert.match(source, /\.renderingMode\(\.template\)/);
assert.match(source, /\.foregroundStyle\(Color\.white\)/);
assert.match(source, /static let compactTimeColumnWidth: CGFloat = 44/);

const logoAssetDirectory = path.join(
  __dirname,
  '..',
  'ios',
  'Widget',
  'Assets.xcassets',
  'TruthLogo.imageset'
);
const logoContents = JSON.parse(
  fs.readFileSync(path.join(logoAssetDirectory, 'Contents.json'), 'utf8')
);
assert.equal(logoContents.images[0].filename, 'TruthLogo.png');
assert.equal(fs.existsSync(path.join(logoAssetDirectory, 'TruthLogo.png')), true);
const logoPNG = fs.readFileSync(path.join(logoAssetDirectory, 'TruthLogo.png'));
assert.equal(logoPNG.readUInt32BE(16), 1024);
assert.equal(logoPNG[25], 6);

console.log('Dynamic Island layout tests passed.');
