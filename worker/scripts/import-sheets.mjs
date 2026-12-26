// One-time copy of a user's old Google Sheet into D1.
//
//   npm run import -- --list [--remote]
//   npm run import -- --sheet <spreadsheetId> --roster <rosterId> [--from yyyy-MM-dd] [--remote]
//
// The owner must first sign in to the new app and create the roster; --list
// shows its ID. Without --remote this uses the local development database.
// The Google key is read from ENCODED_JSON_KEY in ../.env.
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { parseArgs, parseEnv } from "node:util";
import { importPKCS8, SignJWT } from "jose";
import { parseRows, parseTabName, toSql } from "./sheet-data.mjs";

const root = path.join(import.meta.dirname, "..");
const { values: args } = parseArgs({
  options: {
    list: { type: "boolean" },
    sheet: { type: "string" },
    roster: { type: "string" },
    from: { type: "string" },
    remote: { type: "boolean" },
  },
});
if (args.from && !/^\d{4}-\d{2}-\d{2}$/.test(args.from)) {
  throw new Error("--from must be yyyy-MM-dd");
}
const target = args.remote ? "--remote" : "--local";

function wrangler(...params) {
  return execFileSync(
    process.execPath,
    [
      path.join(root, "node_modules/wrangler/bin/wrangler.js"),
      "d1", "execute", "dutylog", target, "--yes", ...params,
    ],
    { cwd: root, encoding: "utf8", stdio: ["inherit", "pipe", "inherit"] },
  );
}

function listRosters() {
  const output = wrangler(
    "--json",
    "--command",
    `SELECT r.id, r.name AS roster, u.name AS owner
     FROM rosters r JOIN users u ON u.id = r.owner_id ORDER BY u.name, r.name`,
  );
  return JSON.parse(output)[0].results;
}

async function googleGet() {
  const env = parseEnv(readFileSync(path.join(root, "../.env"), "utf8"));
  if (!env.ENCODED_JSON_KEY) throw new Error("ENCODED_JSON_KEY is not in .env");
  const key = JSON.parse(Buffer.from(env.ENCODED_JSON_KEY, "base64"));
  const tokenUrl = "https://oauth2.googleapis.com/token";
  const assertion = await new SignJWT({
    scope: "https://www.googleapis.com/auth/spreadsheets.readonly",
  })
    .setProtectedHeader({ alg: "RS256" })
    .setIssuer(key.client_email)
    .setAudience(tokenUrl)
    .setIssuedAt()
    .setExpirationTime("10m")
    .sign(await importPKCS8(key.private_key, "RS256"));
  const get = async (url, init) => {
    const response = await fetch(url, init);
    if (!response.ok) {
      throw new Error(`Google returned ${response.status}: ${await response.text()}`);
    }
    return response.json();
  };
  const { access_token } = await get(tokenUrl, {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  return (url) =>
    get(url, { headers: { Authorization: `Bearer ${access_token}` } });
}

async function readSheet(spreadsheetId) {
  const get = await googleGet();
  const base = `https://sheets.googleapis.com/v4/spreadsheets/${encodeURIComponent(spreadsheetId)}`;
  const { sheets } = await get(`${base}?fields=sheets.properties.title`);
  const duties = [];
  for (const { properties } of sheets) {
    const month = parseTabName(properties.title);
    if (!month) {
      console.log(`Ignoring tab "${properties.title}"`);
      continue;
    }
    // Google allows only 60 reads a minute.
    const lastDay = new Date(Date.UTC(month.year, month.month, 0));
    if (args.from && lastDay.toISOString().slice(0, 10) < args.from) continue;
    const { values = [] } = await get(`${base}/values/${properties.title}`);
    const parsed = parseRows(month, values);
    parsed.warnings.forEach((warning) => console.warn(`  ! ${warning}`));
    console.log(`${properties.title}: ${parsed.duties.length} days`);
    duties.push(...parsed.duties);
  }
  return duties;
}

if (args.list) {
  console.table(listRosters());
} else if (args.sheet && args.roster) {
  const roster = listRosters().find(({ id }) => id === args.roster);
  if (!roster) throw new Error("No roster with that ID. Try --list.");
  const duties = (await readSheet(args.sheet)).filter(
    ({ date }) => !args.from || date >= args.from,
  );
  if (duties.length === 0) throw new Error("No duties found in that sheet.");
  const dir = mkdtempSync(path.join(tmpdir(), "dutylog-"));
  try {
    const file = path.join(dir, "import.sql");
    writeFileSync(file, toSql(roster.id, duties));
    wrangler("--file", file);
  } finally {
    rmSync(dir, { recursive: true });
  }
  console.log(
    `Imported ${duties.length} days into "${roster.roster}" (${roster.owner}), ` +
      `${args.remote ? "live" : "local"} database. Days already there were kept.`,
  );
} else {
  console.error("Usage: see the top of scripts/import-sheets.mjs");
  process.exitCode = 1;
}
