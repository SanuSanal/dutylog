// Public settings, safe to ship in the app. Never put secrets here.

/// The Worker that serves both the website and the API. Its host must also be in
/// AndroidManifest.xml, or share links won't open the app.
const siteUrl = 'https://dutylog.sanalmachingal37.workers.dev';

/// Override for local testing with `--dart-define=API_BASE_URL=...`.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: '$siteUrl/api',
);

/// OAuth *web* client ID. Must equal GOOGLE_CLIENT_ID in worker/wrangler.jsonc.
const googleServerClientId = String.fromEnvironment(
  'GOOGLE_SERVER_CLIENT_ID',
  defaultValue: '25504840593-1r43kr9311biqbomfhd71jbent8qq8v6.apps.googleusercontent.com',
);

const shareLinkBase = '$siteUrl/save';
const privacyPolicyUrl = '$siteUrl/privacy';
