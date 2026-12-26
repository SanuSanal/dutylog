import { applyD1Migrations } from "cloudflare:test";
import { env } from "cloudflare:workers";
import { exportJWK, generateKeyPair, SignJWT } from "jose";
import { beforeAll, describe, expect, it, vi } from "vitest";
import worker from "../src/index";

const google = await generateKeyPair("RS256", { extractable: true });
let nextIp = 0;

beforeAll(async () => {
  await applyD1Migrations(env.DB, env.TEST_MIGRATIONS);
  const jwk = { ...(await exportJWK(google.publicKey)), kid: "k", alg: "RS256" };
  vi.spyOn(globalThis, "fetch").mockImplementation(async (input) => {
    expect(String(input instanceof Request ? input.url : input)).toBe(
      "https://www.googleapis.com/oauth2/v3/certs",
    );
    return Response.json({ keys: [jwk] });
  });
});

async function call(
  method: string,
  path: string,
  { token, body, ip }: { token?: string; body?: unknown; ip?: string } = {},
) {
  const headers = new Headers({
    "CF-Connecting-IP": ip ?? `10.0.0.${nextIp++}`,
  });
  if (token) headers.set("Authorization", `Bearer ${token}`);
  const response = await worker.fetch!(
    new Request(`https://api.test/api${path}`, {
      method,
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
    }) as never,
    env,
    {} as never,
  );
  const text = await response.text();
  return { status: response.status, body: text ? JSON.parse(text) : null };
}

function idToken({
  sub = "anju",
  aud = "test-client",
  iss = "https://accounts.google.com",
  exp = "1h",
  key = google.privateKey,
}: Record<string, any> = {}) {
  return new SignJWT({ name: `Name of ${sub}` })
    .setProtectedHeader({ alg: "RS256", kid: "k" })
    .setSubject(sub)
    .setAudience(aud)
    .setIssuer(iss)
    .setIssuedAt()
    .setExpirationTime(exp)
    .sign(key);
}

async function signIn(sub: string): Promise<string> {
  const result = await call("POST", "/auth/google", {
    body: { idToken: await idToken({ sub }) },
  });
  expect(result.status).toBe(200);
  return result.body.token;
}

async function rosterFor(token: string, name = "Anju"): Promise<string> {
  const result = await call("POST", "/rosters", { token, body: { name } });
  expect(result.status).toBe(201);
  return result.body.id;
}

const december = "from=2026-12-01&to=2026-12-31";

describe("sign-in", () => {
  it("accepts a valid Google token and reuses the account", async () => {
    const first = await signIn("same");
    const second = await signIn("same");
    expect(first).not.toBe(second);
    const id = await rosterFor(first);
    const list = await call("GET", "/rosters", { token: second });
    expect(list.body.rosters).toEqual([{ id, name: "Anju" }]);
  });

  it("rejects forged, expired and foreign tokens", async () => {
    const other = await generateKeyPair("RS256");
    for (const bad of [
      await idToken({ key: other.privateKey }),
      await idToken({ exp: "-1h" }),
      await idToken({ aud: "another-app" }),
      await idToken({ iss: "https://evil.example" }),
      "not-a-token",
    ]) {
      const result = await call("POST", "/auth/google", {
        body: { idToken: bad },
      });
      expect(result.status).toBe(401);
    }
  });

  it("is rate limited per address", async () => {
    const statuses = [];
    for (let i = 0; i < 25; i++) {
      statuses.push(
        (await call("POST", "/auth/google", { body: {}, ip: "9.9.9.9" }))
          .status,
      );
    }
    expect(statuses[0]).toBe(400);
    expect(statuses.at(-1)).toBe(429);
  });

  it("ends the session on logout and on expiry", async () => {
    const token = await signIn("leaver");
    expect((await call("POST", "/auth/logout", { token })).status).toBe(204);
    expect((await call("GET", "/rosters", { token })).status).toBe(401);

    const expired = await signIn("sleeper");
    await env.DB.prepare(
      `UPDATE sessions SET expires_at = 1 WHERE user_id =
       (SELECT id FROM users WHERE google_sub = 'sleeper')`,
    ).run();
    expect((await call("GET", "/rosters", { token: expired })).status).toBe(401);
  });

  it("never stores a usable token", async () => {
    const token = await signIn("hashed");
    const { results } = await env.DB.prepare("SELECT * FROM sessions").all();
    expect(JSON.stringify(results)).not.toContain(token);
  });
});

describe("addresses", () => {
  const send = (path: string, method: string) =>
    worker.fetch!(
      new Request(`https://api.test${path}`, {
        method,
        headers: { Origin: "https://evil.example" },
      }) as never,
      env,
      {} as never,
    );

  it("only answers under /api", async () => {
    expect((await send("/shared/duties", "GET")).status).toBe(404);
    expect((await send("/api/shared/duties", "GET")).status).toBe(403);
  });

  it("gives other websites no access", async () => {
    for (const method of ["OPTIONS", "DELETE"]) {
      const response = await send("/api/account", method);
      expect(response.status).toBe(401);
      expect(response.headers.has("Access-Control-Allow-Origin")).toBe(false);
    }
  });
});

describe("duties", () => {
  it("saves, overwrites and reads back a range", async () => {
    const token = await signIn("writer");
    const id = await rosterFor(token);
    const path = `/rosters/${id}/duties`;
    await call("PUT", `${path}/2026-12-25`, { token, body: { type: "D" } });
    await call("PUT", `${path}/2026-12-25`, {
      token,
      body: { type: "N", comment: "it's; swapped" },
    });
    await call("PUT", `${path}/2027-01-01`, { token, body: { type: "M" } });

    const result = await call("GET", `${path}?${december}`, { token });
    expect(result.body).toEqual({
      rosterId: id,
      name: "Anju",
      duties: [{ date: "2026-12-25", type: "N", comment: "it's; swapped" }],
    });
  });

  it("stores an off day only if it has a comment", async () => {
    const token = await signIn("resting");
    const path = `/rosters/${await rosterFor(token)}/duties`;
    const put = (date: string, body: unknown) =>
      call("PUT", `${path}/${date}`, { token, body });
    for (const date of ["2026-12-01", "2026-12-02", "2026-12-03"]) {
      await put(date, { type: "D", comment: "Ward 3" });
    }
    expect(await put("2026-12-01", { type: "O", comment: " \n" })).toEqual({
      status: 200,
      body: { date: "2026-12-01", type: "O", comment: "" },
    });
    await put("2026-12-02", { type: "O", comment: "Leave" });

    const result = await call("GET", `${path}?${december}`, { token });
    expect(result.body.duties).toEqual([
      { date: "2026-12-02", type: "O", comment: "Leave" },
      { date: "2026-12-03", type: "D", comment: "Ward 3" },
    ]);
  });

  it("clears plain off days saved by older versions", async () => {
    const token = await signIn("migrated");
    const id = await rosterFor(token);
    const insert = env.DB.prepare("INSERT INTO duties VALUES (?, ?, ?, ?)");
    await env.DB.batch([
      insert.bind(id, "2026-12-01", "O", ""),
      insert.bind(id, "2026-12-02", "O", " \n"),
      insert.bind(id, "2026-12-03", "O", "Leave"),
      insert.bind(id, "2026-12-04", "N", ""),
    ]);
    const cleanup = env.TEST_MIGRATIONS.find(({ name }) =>
      name.startsWith("0002"),
    )!;
    for (const query of cleanup.queries) await env.DB.prepare(query).run();

    const result = await call("GET", `/rosters/${id}/duties?${december}`, {
      token,
    });
    expect(result.body.duties).toEqual([
      { date: "2026-12-03", type: "O", comment: "Leave" },
      { date: "2026-12-04", type: "N", comment: "" },
    ]);
  });

  it("rejects invalid input", async () => {
    const token = await signIn("invalid");
    const id = await rosterFor(token);
    const path = `/rosters/${id}/duties`;
    const put = (date: string, body: unknown) =>
      call("PUT", `${path}/${date}`, { token, body });
    expect((await put("2026-02-30", { type: "D" })).status).toBe(400);
    expect((await put("2026-12-01", { type: "X" })).status).toBe(400);
    expect((await put("2026-12-01", [])).status).toBe(400);
    expect(
      (await put("2026-12-01", { type: "D", comment: "x".repeat(501) })).status,
    ).toBe(400);
    for (const query of [
      "",
      "?from=2026-12-31&to=2026-12-01",
      "?from=2020-01-01&to=2026-12-01",
    ]) {
      expect((await call("GET", path + query, { token })).status).toBe(400);
    }
    expect(
      (await call("POST", "/rosters", { token, body: { name: " " } })).status,
    ).toBe(400);
  });
});

describe("access control", () => {
  it("hides a roster from everyone but its owner", async () => {
    const owner = await signIn("owner");
    const stranger = await signIn("stranger");
    const id = await rosterFor(owner);
    for (const token of [stranger, undefined]) {
      const expected = token ? 404 : 401;
      const attempts = [
        call("GET", `/rosters/${id}/duties?${december}`, { token }),
        call("PUT", `/rosters/${id}/duties/2026-12-01`, {
          token,
          body: { type: "D" },
        }),
        call("POST", `/rosters/${id}/shares`, { token }),
        call("DELETE", `/rosters/${id}/shares`, { token }),
        call("DELETE", `/rosters/${id}`, { token }),
      ];
      for (const attempt of await Promise.all(attempts)) {
        expect(attempt.status).toBe(expected);
      }
    }
    const stillThere = await call("GET", "/rosters", { token: owner });
    expect(stillThere.body.rosters).toHaveLength(1);
  });

  it("lets a share link view, never edit, until revoked", async () => {
    const owner = await signIn("sharer");
    const id = await rosterFor(owner);
    await call("PUT", `/rosters/${id}/duties/2026-12-05`, {
      token: owner,
      body: { type: "E" },
    });
    const { body: share } = await call("POST", `/rosters/${id}/shares`, {
      token: owner,
    });
    const view = () =>
      call("GET", `/shared/duties?${december}`, { token: share.token });

    const viewed = (await view()).body;
    expect(viewed.duties).toHaveLength(1);
    // Lets the app tell rosters of the same name apart.
    expect(viewed.rosterId).toBe(id);
    const edit = await call("PUT", `/rosters/${id}/duties/2026-12-05`, {
      token: share.token,
      body: { type: "O" },
    });
    expect(edit.status).toBe(401);

    await call("DELETE", `/rosters/${id}/shares`, { token: owner });
    expect((await view()).status).toBe(403);
  });

  it("does not accept a session token as a share token", async () => {
    const token = await signIn("mixer");
    const result = await call("GET", `/shared/duties?${december}`, { token });
    expect(result.status).toBe(403);
  });

  it("deletes a roster with its duties and links", async () => {
    const token = await signIn("deleter");
    const id = await rosterFor(token);
    await call("PUT", `/rosters/${id}/duties/2026-12-05`, {
      token,
      body: { type: "E" },
    });
    await call("POST", `/rosters/${id}/shares`, { token });
    expect((await call("DELETE", `/rosters/${id}`, { token })).status).toBe(204);
    for (const table of ["duties", "share_links"]) {
      const row = await env.DB.prepare(
        `SELECT COUNT(*) AS n FROM ${table} WHERE roster_id = ?`,
      )
        .bind(id)
        .first<{ n: number }>();
      expect(row!.n).toBe(0);
    }
  });

  it("deletes an account with everything in it, and nothing else", async () => {
    const other = await signIn("bystander");
    await rosterFor(other);
    const token = await signIn("quitter");
    const id = await rosterFor(token);
    await call("PUT", `/rosters/${id}/duties/2026-12-05`, {
      token,
      body: { type: "E" },
    });
    const { body: share } = await call("POST", `/rosters/${id}/shares`, {
      token,
    });
    const secondDevice = await signIn("quitter");

    expect((await call("DELETE", "/account")).status).toBe(401);
    expect(
      (await call("DELETE", "/account", { token: share.token })).status,
    ).toBe(401);
    expect((await call("DELETE", "/account", { token })).status).toBe(204);

    for (const old of [token, secondDevice]) {
      expect((await call("GET", "/rosters", { token: old })).status).toBe(401);
    }
    const shared = await call("GET", `/shared/duties?${december}`, {
      token: share.token,
    });
    expect(shared.status).toBe(403);
    const left = await env.DB.prepare(
      `SELECT (SELECT COUNT(*) FROM users WHERE google_sub = 'quitter') AS users,
              (SELECT COUNT(*) FROM rosters WHERE id = ?1) AS rosters,
              (SELECT COUNT(*) FROM duties WHERE roster_id = ?1) AS duties`,
    )
      .bind(id)
      .first();
    expect(left).toEqual({ users: 0, rosters: 0, duties: 0 });
    const kept = await call("GET", "/rosters", { token: other });
    expect(kept.body.rosters).toHaveLength(1);
  });

  it("returns 404 for unknown routes", async () => {
    const token = await signIn("lost");
    for (const path of ["/", "/nope", "/rosters/a/b/c/d"]) {
      expect((await call("GET", path, { token })).status).toBe(404);
    }
  });
});
