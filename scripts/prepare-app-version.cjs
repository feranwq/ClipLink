const fs = require('node:fs');
const path = require('node:path');

function parseReleaseVersion(releaseTag) {
  const match = /^v(\d+)\.(\d+)\.(\d+)$/.exec(releaseTag);
  if (!match) {
    throw new Error(`Expected a release tag like v1.2.3, received: ${releaseTag}`);
  }

  const major = Number(match[1]);
  const minor = Number(match[2]);
  const patch = Number(match[3]);
  if (minor >= 1000 || patch >= 1000) {
    throw new Error('Release minor and patch components must each be below 1000');
  }

  // Keep all tag-derived builds above the legacy 1.0.0 package (versionCode 1000000).
  const versionCode = 1000000 + major * 1000000 + minor * 1000 + patch;
  if (!Number.isSafeInteger(versionCode) || versionCode < 1 || versionCode > 2147483647) {
    throw new Error(`Release versionCode is outside the HarmonyOS range: ${versionCode}`);
  }

  return {
    versionName: `${major}.${minor}.${patch}`,
    versionCode,
  };
}

function prepareAppVersion({
  appPath = path.resolve(__dirname, '../AppScope/app.json5'),
  releaseTag,
}) {
  const version = parseReleaseVersion(releaseTag);
  const original = fs.readFileSync(appPath, 'utf8');
  if (!/\"versionCode\"\s*:\s*\d+/.test(original) ||
      !/\"versionName\"\s*:\s*\"[^\"]*\"/.test(original)) {
    throw new Error(`Could not find version metadata in ${appPath}`);
  }
  let updated = original.replace(
    /(\"versionCode\"\s*:\s*)\d+/,
    `$1${version.versionCode}`
  );
  updated = updated.replace(
    /(\"versionName\"\s*:\s*)\"[^\"]*\"/,
    `$1\"${version.versionName}\"`
  );
  fs.writeFileSync(appPath, updated);
  return version;
}

if (require.main === module) {
  const result = prepareAppVersion({ releaseTag: process.argv[2] || '' });
  console.log(`Prepared HarmonyOS version ${result.versionName} (${result.versionCode})`);
}

module.exports = {
  parseReleaseVersion,
  prepareAppVersion,
};
