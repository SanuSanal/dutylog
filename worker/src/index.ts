import {
  bearerToken,
  hashToken,
  newToken,
  verifyGoogleIdToken,
} from "./auth";

const SESSION_MS = 180 * 24 * 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;
const MAX_RANGE_DAYS = 100;
const MAX_NAME = 40;
const MAX_COMMENT = 500;
const MAX_BODY = 16 * 1024;
const MAX_ROSTERS = 20;
const DUTY_TYPES = ["M", "E", "D", "N", "O"];

class HttpError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

interface Roster {
  id: string;
  name: string;
}

export default {
  async fetch(request, env): Promise<Response> {
    const fromSite = request.headers.get("Origin") === env.SITE_ORIGIN;
    const response =
      fromSite && request.method === "OPTIONS"
        ? noContent()
        : await respond(request, env);
    if (fromSite) {
      response.headers.set("Access-Control-Allow-Origin", env.SITE_ORIGIN);
      response.headers.set("Access-Control-Allow-Methods", "GET, POST, DELETE");
      response.headers.set(
        "Access-Control-Allow-Headers",
        "Authorization, Content-Type",
      );
    }
    return response;
  },
} satisfies ExportedHandler<Env>;

async function respond(request: Request, env: Env): Promise<Response> {
  try {
    return await route(request, env);
  } catch (error) {
    if (error instanceof HttpError) {
      return json({ error: error.message }, error.status);
    }
    console.error(error);
    return json({ error: "Something went wrong" }, 500);
  }
}

async function route(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const [resource, id, sub, date, ...rest] = url.pathname.slice(1).split("/");
  if (rest.length > 0) throw notFound();
  const endpoint = `${request.method} /${[
    resource,
    resource === "rosters" && id ? ":id" : id,
    sub,
    date && ":date",
  ]
    .filter((part) => part !== undefined)
    .join("/")}`;

  switch (endpoint) {
    case "POST /auth/google":
      return signIn(request, env);
    case "GET /shared/duties":
      return dutiesResponse(env, await sharedRoster(request, env), url);
  }

  const userId = await requireUser(request, env);
  switch (endpoint) {
    case "POST /auth/logout":
      await env.DB.prepare("DELETE FROM sessions WHERE token_hash = ?")
        .bind(await hashToken(bearerToken(request)!))
        .run();
      return noContent();
    case "DELETE /account":
      // Sessions, rosters, duties and share links go with it (ON DELETE CASCADE).
      await env.DB.prepare("DELETE FROM users WHERE id = ?").bind(userId).run();
      return noContent();
    case "GET /rosters": {
      const { results } = await env.DB.prepare(
        "SELECT id, name FROM rosters WHERE owner_id = ? ORDER BY created_at, id",
      )
        .bind(userId)
        .all<Roster>();
      return json({ rosters: results });
    }
    case "POST /rosters":
      return createRoster(request, env, userId);
  }

  if (resource !== "rosters" || !id) throw notFound();
  const roster = await ownedRoster(env, userId, id);
  switch (endpoint) {
    case "DELETE /rosters/:id":
      await env.DB.prepare("DELETE FROM rosters WHERE id = ?")
        .bind(roster.id)
        .run();
      return noContent();
    case "GET /rosters/:id/duties":
      return dutiesResponse(env, roster, url);
    case "PUT /rosters/:id/duties/:date":
      return saveDuty(request, env, roster, date);
    case "POST /rosters/:id/shares": {
      const token = newToken();
      await env.DB.prepare(
        "INSERT INTO share_links (token_hash, roster_id) VALUES (?, ?)",
      )
        .bind(await hashToken(token), roster.id)
        .run();
      return json({ token }, 201);
    }
    case "DELETE /rosters/:id/shares":
      await env.DB.prepare("DELETE FROM share_links WHERE roster_id = ?")
        .bind(roster.id)
        .run();
      return noContent();
  }
  throw notFound();
}

async function signIn(request: Request, env: Env): Promise<Response> {
  const ip = request.headers.get("CF-Connecting-IP") ?? "unknown";
  const { success } = await env.AUTH_LIMITER.limit({ key: ip });
  if (!success) throw new HttpError(429, "Too many attempts, try again soon");

  const { idToken } = await readJson(request);
  if (typeof idToken !== "string") throw badRequest("idToken is required");
  const google = await verifyGoogleIdToken(idToken, env.GOOGLE_CLIENT_ID);
  if (!google) throw new HttpError(401, "Google sign-in was not accepted");

  const user = await env.DB.prepare(
    `INSERT INTO users (id, google_sub, name) VALUES (?, ?, ?)
     ON CONFLICT (google_sub) DO UPDATE SET name = excluded.name
     RETURNING id, name`,
  )
    .bind(crypto.randomUUID(), google.sub, google.name)
    .first<{ id: string; name: string }>();

  const token = newToken();
  const now = Date.now();
  await env.DB.batch([
    env.DB.prepare(
      "DELETE FROM sessions WHERE user_id = ? AND expires_at <= ?",
    ).bind(user!.id, now),
    env.DB.prepare(
      "INSERT INTO sessions (token_hash, user_id, expires_at) VALUES (?, ?, ?)",
    ).bind(await hashToken(token), user!.id, now + SESSION_MS),
  ]);
  return json({ token, name: user!.name });
}

async function requireUser(request: Request, env: Env): Promise<string> {
  const token = bearerToken(request);
  const session =
    token &&
    (await env.DB.prepare(
      "SELECT user_id FROM sessions WHERE token_hash = ? AND expires_at > ?",
    )
      .bind(await hashToken(token), Date.now())
      .first<{ user_id: string }>());
  if (!session) throw new HttpError(401, "Please sign in again");
  return session.user_id;
}

/** Someone else's roster gives the same 404 as one that does not exist. */
async function ownedRoster(
  env: Env,
  userId: string,
  id: string,
): Promise<Roster> {
  const roster = await env.DB.prepare(
    "SELECT id, name FROM rosters WHERE id = ? AND owner_id = ?",
  )
    .bind(id, userId)
    .first<Roster>();
  if (!roster) throw notFound();
  return roster;
}

async function sharedRoster(request: Request, env: Env): Promise<Roster> {
  const token = bearerToken(request);
  const roster =
    token &&
    (await env.DB.prepare(
      `SELECT r.id, r.name FROM share_links s
       JOIN rosters r ON r.id = s.roster_id WHERE s.token_hash = ?`,
    )
      .bind(await hashToken(token))
      .first<Roster>());
  if (!roster) throw new HttpError(403, "This link is no longer shared");
  return roster;
}

async function createRoster(
  request: Request,
  env: Env,
  userId: string,
): Promise<Response> {
  const body = await readJson(request);
  const name = typeof body.name === "string" ? body.name.trim() : "";
  if (!name || name.length > MAX_NAME) {
    throw badRequest(`Name must be 1 to ${MAX_NAME} characters`);
  }
  const roster = await env.DB.prepare(
    `INSERT INTO rosters (id, owner_id, name)
     SELECT ?1, ?2, ?3
     WHERE (SELECT COUNT(*) FROM rosters WHERE owner_id = ?2) < ?4
     RETURNING id, name`,
  )
    .bind(crypto.randomUUID(), userId, name, MAX_ROSTERS)
    .first<Roster>();
  if (!roster) throw new HttpError(409, `You can have ${MAX_ROSTERS} rosters`);
  return json(roster, 201);
}

async function dutiesResponse(
  env: Env,
  roster: Roster,
  url: URL,
): Promise<Response> {
  const from = parseDate(url.searchParams.get("from"));
  const to = parseDate(url.searchParams.get("to"));
  const days = (Date.parse(to) - Date.parse(from)) / DAY_MS;
  if (days < 0 || days > MAX_RANGE_DAYS) {
    throw badRequest(`Range must be 0 to ${MAX_RANGE_DAYS} days`);
  }
  const { results } = await env.DB.prepare(
    `SELECT date, type, comment FROM duties
     WHERE roster_id = ? AND date BETWEEN ? AND ? ORDER BY date`,
  )
    .bind(roster.id, from, to)
    .all();
  return json({ name: roster.name, duties: results });
}

async function saveDuty(
  request: Request,
  env: Env,
  roster: Roster,
  rawDate: string,
): Promise<Response> {
  const date = parseDate(rawDate);
  const { type, comment = "" } = await readJson(request);
  if (typeof type !== "string" || !DUTY_TYPES.includes(type)) {
    throw badRequest("Unknown duty type");
  }
  if (typeof comment !== "string" || comment.length > MAX_COMMENT) {
    throw badRequest(`Comment must be at most ${MAX_COMMENT} characters`);
  }
  await env.DB.prepare(
    `INSERT INTO duties (roster_id, date, type, comment) VALUES (?, ?, ?, ?)
     ON CONFLICT (roster_id, date)
     DO UPDATE SET type = excluded.type, comment = excluded.comment`,
  )
    .bind(roster.id, date, type, comment)
    .run();
  return json({ date, type, comment });
}

/** Accepts only real calendar dates written as yyyy-MM-dd. */
function parseDate(value: string | null): string {
  if (value && /^\d{4}-\d{2}-\d{2}$/.test(value)) {
    const time = Date.parse(`${value}T00:00:00Z`);
    if (
      !Number.isNaN(time) &&
      new Date(time).toISOString().startsWith(value)
    ) {
      return value;
    }
  }
  throw badRequest("Dates must be yyyy-MM-dd");
}

async function readJson(request: Request): Promise<Record<string, unknown>> {
  const text = await request.text();
  if (text.length > MAX_BODY) throw new HttpError(413, "Request too large");
  try {
    const body: unknown = JSON.parse(text);
    if (body && typeof body === "object" && !Array.isArray(body)) {
      return body as Record<string, unknown>;
    }
  } catch {
    // Reported below.
  }
  throw badRequest("Expected a JSON object");
}

function json(body: unknown, status = 200): Response {
  return Response.json(body, {
    status,
    headers: { "Cache-Control": "no-store" },
  });
}

const noContent = () => new Response(null, { status: 204 });
const notFound = () => new HttpError(404, "Not found");
const badRequest = (message: string) => new HttpError(400, message);
