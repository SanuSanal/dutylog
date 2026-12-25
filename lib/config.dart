/// Public settings, safe to ship in the app. Never put secrets here.
///
/// Override for local testing with `--dart-define=API_BASE_URL=...`.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://dutylog-api.REPLACE_ME.workers.dev',
);

/// OAuth *web* client ID. Must equal GOOGLE_CLIENT_ID in worker/wrangler.jsonc.
const googleServerClientId = String.fromEnvironment(
  'GOOGLE_SERVER_CLIENT_ID',
  defaultValue: 'REPLACE_ME.apps.googleusercontent.com',
);

const shareLinkBase = 'https://dutylogshare.web.app/save';
const privacyPolicyUrl = 'https://dutylogshare.web.app/privacy.html';
