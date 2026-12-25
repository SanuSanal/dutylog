import { createRemoteJWKSet, errors, jwtVerify } from "jose";

const googleKeys = createRemoteJWKSet(
  new URL("https://www.googleapis.com/oauth2/v3/certs"),
);

export interface GoogleUser {
  sub: string;
  name: string;
}

/** Returns null if the token is not a valid Google ID token for this app. */
export async function verifyGoogleIdToken(
  idToken: string,
  clientId: string,
): Promise<GoogleUser | null> {
  try {
    const { payload } = await jwtVerify(idToken, googleKeys, {
      algorithms: ["RS256"],
      issuer: ["https://accounts.google.com", "accounts.google.com"],
      audience: clientId,
      requiredClaims: ["sub", "exp"],
    });
    const name = typeof payload.name === "string" ? payload.name : "";
    return { sub: payload.sub!, name };
  } catch (error) {
    // A failure to reach Google is our problem, not a bad token.
    if (error instanceof errors.JWKSTimeout) throw error;
    if (error instanceof errors.JOSEError && error.code !== "ERR_JOSE_GENERIC") {
      return null;
    }
    throw error;
  }
}

/** 256 random bits, base64url encoded. */
export function newToken(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32));
  return btoa(String.fromCharCode(...bytes))
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replaceAll("=", "");
}

export async function hashToken(token: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(token),
  );
  return [...new Uint8Array(digest)]
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

export function bearerToken(request: Request): string | null {
  const match = /^Bearer ([\w-]+)$/.exec(
    request.headers.get("Authorization") ?? "",
  );
  return match ? match[1] : null;
}
