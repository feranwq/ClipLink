const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '..');

function read(relativePath) {
  return fs.readFileSync(path.join(root, relativePath), 'utf8');
}

test('uses EasyLink bearer API-key auth without forwarding it to object URLs', () => {
  const http = read('entry/src/main/ets/services/HttpClient.ets');
  assert.match(http, /Authorization = `Bearer \$\{this\.apiKey\}`/);
  assert.match(
    http,
    /putExternalArrayBuffer[\s\S]+requestArrayBufferUpload\(url, data, contentType, false, headers\)/
  );
  assert.doesNotMatch(http, /Basic \$\{/);
});

test('resolves EasyLink identity and implements the object transfer contract', () => {
  const service = read('entry/src/main/ets/services/EasyLinkService.ets');
  assert.match(service, /\/api\/account\/usage/);
  assert.match(service, /\/api\/storage\/upload-ticket/);
  assert.match(service, /\/api\/storage\/upload-complete/);
  assert.match(service, /\/api\/storage\/download-ticket/);
  assert.match(service, /Never fall back after the object PUT succeeds/);
});

test('scopes local history by resolved server user and channel', () => {
  const config = read('entry/src/main/ets/services/ConfigService.ets');
  const history = read('entry/src/main/ets/services/HistoryStorageService.ets');
  assert.match(config, /official\|\$\{origin\}\|\$\{server\.resolvedUserId\}\|\$\{server\.resolvedChannelId\}/);
  assert.match(history, /PRIMARY KEY \(scope, profileHash\)/);
  assert.match(history, /predicates\.equalTo\('scope', scope\)/);
});

test('supports image upload and keeps history images on demand', () => {
  const home = read('entry/src/main/ets/pages/HomePage.ets');
  const history = read('entry/src/main/ets/pages/HistoryPage.ets');
  assert.match(home, /uploadImageContent/);
  assert.match(home, /remoteContentId === this\.lastRemoteContentId/);
  assert.match(history, /\[Tap to download image\]/);
  assert.doesNotMatch(history, /loadImagePreviews/);
});

test('applies the fixed automatic-download policy and acknowledges skipped profiles', () => {
  const policy = read('entry/src/main/ets/utils/SyncPolicyUtil.ets');
  const home = read('entry/src/main/ets/pages/HomePage.ets');
  assert.match(policy, /MAX_AUTOMATIC_TEXT_BYTES = 1 \* 1024 \* 1024/);
  assert.match(policy, /MAX_AUTOMATIC_IMAGE_BYTES = 5 \* 1024 \* 1024/);
  assert.match(home, /shouldAutomaticallyDownloadProfile\(profile\.type, profile\.hasData, profile\.size\)/);
  assert.match(
    home,
    /if \([\s\S]*isAutomatic &&[\s\S]*!shouldAutomaticallyDownloadProfile[\s\S]+this\.lastRemoteContentId = remoteContentId/
  );
});

test('invalidates Home and History state after connection scope changes', () => {
  const ability = read('entry/src/main/ets/entryability/EntryAbility.ets');
  const settings = read('entry/src/main/ets/pages/SettingsPage.ets');
  const home = read('entry/src/main/ets/pages/HomePage.ets');
  const history = read('entry/src/main/ets/pages/HistoryPage.ets');
  assert.match(ability, /AppStorage\.setOrCreate\('configScopeToken', 0\)/);
  assert.match(settings, /this\.configScopeToken \+= 1/);
  assert.match(home, /@Watch\('handleConfigScopeTokenChange'\)/);
  assert.match(history, /@Watch\('handleConfigScopeTokenChange'\)/);
  assert.match(home, /this\.latestHistoryItem = undefined/);
  assert.match(home, /configToken !== this\.configScopeToken/);
  assert.match(history, /this\.historyList = \[\]/);
});

test('uses platform UTF-8 encoding and collision-resistant image object names', () => {
  const hash = read('entry/src/main/ets/utils/HashUtil.ets');
  const imageUtil = read('entry/src/main/ets/utils/ImageUtil.ets');
  const home = read('entry/src/main/ets/pages/HomePage.ets');
  assert.match(hash, /buffer\.from\(text, 'utf-8'\)/);
  assert.doesNotMatch(hash, /stringToBytes/);
  assert.match(imageUtil, /buildImageUploadFileName\(Date\.now\(\), clientDeviceId/);
  assert.match(home, /ImageUtil\.createPngFileName\(config\.clientDeviceId\)/);
});

test('derives release metadata from semver tags before building the HAP', () => {
  const workflow = read('.github/workflows/release.yml');
  const app = read('AppScope/app.json5');
  assert.match(workflow, /node scripts\/prepare-app-version\.cjs "\$GITHUB_REF_NAME"/);
  assert.match(app, /"versionCode": 1000001/);
  assert.match(app, /"versionName": "1\.0\.1"/);
});
