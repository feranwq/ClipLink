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
