const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const {
  parseReleaseVersion,
  prepareAppVersion,
} = require('../scripts/prepare-app-version.cjs');

function makeTempAppFile() {
  const rootDir = fs.mkdtempSync(path.join(os.tmpdir(), 'cliplink-app-version-'));
  const appPath = path.join(rootDir, 'app.json5');
  fs.writeFileSync(appPath, JSON.stringify({ app: { versionCode: 1, versionName: '0.0.1' } }, null, 2));
  return appPath;
}

test('maps a v-prefixed semver tag to monotonic HarmonyOS metadata', () => {
  assert.deepEqual(parseReleaseVersion('v1.2.3'), {
    versionName: '1.2.3',
    versionCode: 2002003,
  });
});

test('updates app.json5 using the release tag', () => {
  const appPath = makeTempAppFile();
  const result = prepareAppVersion({ appPath, releaseTag: 'v2.4.6' });
  const manifest = JSON.parse(fs.readFileSync(appPath, 'utf8'));

  assert.equal(result.versionCode, 3004006);
  assert.equal(manifest.app.versionCode, 3004006);
  assert.equal(manifest.app.versionName, '2.4.6');
});

test('accepts rebuilding the same release metadata', () => {
  const appPath = makeTempAppFile();
  const result = prepareAppVersion({ appPath, releaseTag: 'v0.0.1' });
  assert.equal(result.versionCode, 1000001);
});

test('keeps early repository tags above the legacy package versionCode', () => {
  assert.equal(parseReleaseVersion('v0.0.2').versionCode, 1000002);
});

test('rejects non-semver tags and overflowing components', () => {
  assert.throws(() => parseReleaseVersion('main'), /Expected a release tag/);
  assert.throws(() => parseReleaseVersion('v1.1000.0'), /below 1000/);
});
