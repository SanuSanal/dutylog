const APP_ID = "com.unidexis.dutylog";

/** The time of day outside, named after the app's duty types. */
export function sceneAt(hour) {
  if (hour >= 5 && hour < 11) return "morning";
  if (hour >= 11 && hour < 17) return "day";
  if (hour >= 17 && hour < 21) return "evening";
  return "night";
}

/**
 * Reads a link made by the app: /save?name=…#token=…
 * The token stays in the fragment, which is never sent to a server.
 */
export function readShareLink({ host, pathname, search, hash }) {
  const name = new URLSearchParams(search).get("name");
  const token = new URLSearchParams(hash.slice(1)).get("token");
  if (pathname !== "/save" || !name || !token) return null;
  return {
    name,
    openUrl: `intent://${host}${pathname}${search}${hash}#Intent;scheme=https;package=${APP_ID};end`,
  };
}
