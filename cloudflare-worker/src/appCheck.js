const APP_CHECK_JWKS_URL = "https://firebaseappcheck.googleapis.com/v1/jwks";
const DEFAULT_JWKS_TTL_MS = 6 * 60 * 60 * 1000;
const MIN_JWKS_TTL_MS = 60 * 1000;
const MAX_JWKS_TTL_MS = 24 * 60 * 60 * 1000;
const STALE_JWKS_GRACE_MS = 24 * 60 * 60 * 1000;
const JWKS_REFRESH_COOLDOWN_MS = 60 * 1000;
const JWKS_FETCH_TIMEOUT_MS = 5_000;
const MAX_APP_CHECK_TOKEN_LENGTH = 4096;
const encoder = new TextEncoder();
const decoder = new TextDecoder();

export class AppCheckUnavailableError extends Error {
  constructor(message) {
    super(message);
    this.name = "AppCheckUnavailableError";
  }
}

export class AppCheckConfigError extends Error {
  constructor(message) {
    super(message);
    this.name = "AppCheckConfigError";
  }
}

let cachedJwks;
let cachedJwksExpiresAt = 0;
let cachedJwksFetchedAt = 0;
let lastJwksRefreshAt = 0;
let inFlightJwksPromise;

export function resetAppCheckJwksCacheForTesting() {
  cachedJwks = undefined;
  cachedJwksExpiresAt = 0;
  cachedJwksFetchedAt = 0;
  lastJwksRefreshAt = 0;
  inFlightJwksPromise = undefined;
}

function decodeBase64Url(value) {
  if (typeof value !== "string" || value.length === 0) {
    throw new Error("Invalid App Check token");
  }
  const normalized = value.replace(/-/g, "+").replace(/_/g, "/");
  const padded = normalized.padEnd(Math.ceil(normalized.length / 4) * 4, "=");
  return Uint8Array.from(atob(padded), (character) => character.charCodeAt(0));
}

function decodeJsonPart(value) {
  try {
    return JSON.parse(decoder.decode(decodeBase64Url(value)));
  } catch {
    throw new Error("Invalid App Check token");
  }
}

function cacheTtl(response) {
  const cacheControl = response.headers.get("Cache-Control") || "";
  const match = cacheControl.match(/max-age=(\d+)/i);
  if (!match) return DEFAULT_JWKS_TTL_MS;
  const ttlMs = Number(match[1]) * 1000;
  return Math.min(Math.max(ttlMs, MIN_JWKS_TTL_MS), MAX_JWKS_TTL_MS);
}

async function loadJwks(fetcher, { forceRefresh = false } = {}) {
  const useCache = fetcher === globalThis.fetch;
  const now = Date.now();
  if (useCache && !forceRefresh && cachedJwks && now < cachedJwksExpiresAt) {
    return { jwks: cachedJwks, fromCache: true };
  }
  if (useCache && forceRefresh && cachedJwks && now - lastJwksRefreshAt < JWKS_REFRESH_COOLDOWN_MS) {
    return { jwks: cachedJwks, fromCache: true };
  }
  if (useCache && inFlightJwksPromise) {
    try {
      return { jwks: await inFlightJwksPromise, fromCache: false };
    } catch (error) {
      if (!forceRefresh && cachedJwks && Date.now() - cachedJwksFetchedAt < STALE_JWKS_GRACE_MS) {
        cachedJwksExpiresAt = Math.max(cachedJwksExpiresAt, Date.now() + JWKS_REFRESH_COOLDOWN_MS);
        console.warn(JSON.stringify({ event: "app_check_jwks_stale_fallback", detail: error.message }));
        return { jwks: cachedJwks, fromCache: true };
      }
      throw error;
    }
  }
  if (useCache && forceRefresh && cachedJwks) {
    lastJwksRefreshAt = now;
  }

  const fetchPromise = (async () => {
    let response;
    try {
      response = await fetcher(APP_CHECK_JWKS_URL, {
        headers: { Accept: "application/json" },
        signal: AbortSignal.timeout(JWKS_FETCH_TIMEOUT_MS),
      });
    } catch {
      throw new AppCheckUnavailableError("App Check keys unavailable");
    }
    if (!response.ok) {
      await response.body?.cancel();
      throw new AppCheckUnavailableError("App Check keys unavailable");
    }
    let jwks;
    try {
      jwks = await response.json();
    } catch {
      throw new AppCheckUnavailableError("Invalid App Check keys");
    }
    if (!Array.isArray(jwks?.keys)) throw new AppCheckUnavailableError("Invalid App Check keys");

    if (useCache) {
      const refreshedAt = Date.now();
      cachedJwks = jwks;
      cachedJwksFetchedAt = refreshedAt;
      cachedJwksExpiresAt = refreshedAt + cacheTtl(response);
      lastJwksRefreshAt = refreshedAt;
    }
    return jwks;
  })();

  if (useCache) {
    inFlightJwksPromise = fetchPromise;
  }
  try {
    return { jwks: await fetchPromise, fromCache: false };
  } catch (error) {
    if (useCache && !forceRefresh && cachedJwks && now - cachedJwksFetchedAt < STALE_JWKS_GRACE_MS) {
      cachedJwksExpiresAt = Math.max(cachedJwksExpiresAt, Date.now() + JWKS_REFRESH_COOLDOWN_MS);
      console.warn(JSON.stringify({ event: "app_check_jwks_stale_fallback", detail: error.message }));
      return { jwks: cachedJwks, fromCache: true };
    }
    throw error;
  } finally {
    if (useCache && inFlightJwksPromise === fetchPromise) {
      inFlightJwksPromise = undefined;
    }
  }
}

export async function verifyFirebaseAppCheckToken(token, env, fetcher = globalThis.fetch) {
  const projectNumber = env.FIREBASE_PROJECT_NUMBER;
  const allowedAppIds = (env.FIREBASE_APP_IDS || "")
    .split(",")
    .map((value) => value.trim())
    .filter(Boolean);
  if (!/^\d+$/.test(projectNumber || "") || allowedAppIds.length === 0) {
    throw new AppCheckConfigError("App Check configuration missing");
  }

  if (typeof token !== "string" || token.length === 0 || token.length > MAX_APP_CHECK_TOKEN_LENGTH) {
    throw new Error("Invalid App Check token");
  }
  const parts = token.split(".");
  if (parts.length !== 3) throw new Error("Invalid App Check token");
  const [encodedHeader, encodedPayload, encodedSignature] = parts;
  const header = decodeJsonPart(encodedHeader);
  const payload = decodeJsonPart(encodedPayload);
  if (header.alg !== "RS256" || header.typ !== "JWT" || typeof header.kid !== "string") {
    throw new Error("Invalid App Check header");
  }

  const { jwks, fromCache } = await loadJwks(fetcher);
  let jwk = jwks.keys.find((key) => key.kid === header.kid && key.kty === "RSA");
  if (!jwk && fromCache) {
    const refreshed = await loadJwks(fetcher, { forceRefresh: true });
    jwk = refreshed.jwks.keys.find((key) => key.kid === header.kid && key.kty === "RSA");
  }
  if (!jwk) throw new Error("Unknown App Check key");
  const publicKey = await crypto.subtle.importKey(
    "jwk",
    jwk,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["verify"],
  );
  const validSignature = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    publicKey,
    decodeBase64Url(encodedSignature),
    encoder.encode(`${encodedHeader}.${encodedPayload}`),
  );
  if (!validSignature) throw new Error("Invalid App Check signature");

  const now = Math.floor(Date.now() / 1000);
  if (payload.iss !== `https://firebaseappcheck.googleapis.com/${projectNumber}`) {
    throw new Error("Invalid App Check issuer");
  }
  const audiences = Array.isArray(payload.aud) ? payload.aud : [payload.aud];
  if (!audiences.includes(`projects/${projectNumber}`)) {
    throw new Error("Invalid App Check audience");
  }
  if (!Number.isInteger(payload.exp) || payload.exp <= now) {
    throw new Error("Expired App Check token");
  }
  if (!Number.isInteger(payload.iat) || payload.iat > now + 60) {
    throw new Error("Invalid App Check issued time");
  }
  if (!allowedAppIds.includes(payload.sub)) {
    throw new Error("Unregistered App Check app id");
  }
  return payload;
}

export async function assessAppCheckRequest(request, env) {
  const mode = (env.APP_CHECK_ENFORCEMENT || "monitor").toLowerCase();
  if (!["off", "monitor", "enforce"].includes(mode)) {
    throw new Error("Invalid App Check enforcement mode");
  }
  if (mode === "off") return { accepted: true, verified: false };

  const token = request.headers.get("X-Firebase-AppCheck");
  if (!token) {
    if (mode === "enforce") {
      console.warn(JSON.stringify({ event: "app_check_rejected", reason: "missing" }));
      return { accepted: false, verified: false, reason: "missing" };
    }
    console.warn(JSON.stringify({ event: "app_check_monitor", reason: "missing" }));
    return { accepted: true, verified: false, reason: "missing" };
  }

  try {
    const payload = await verifyFirebaseAppCheckToken(token, env);
    return { accepted: true, verified: true, appId: payload.sub };
  } catch (error) {
    if (error instanceof AppCheckConfigError) {
      throw error;
    }
    const isUnavailable = error instanceof AppCheckUnavailableError;
    const reason = isUnavailable ? "unavailable" : "invalid";
    if (mode === "enforce") {
      console.warn(JSON.stringify({
        event: isUnavailable ? "app_check_unavailable" : "app_check_rejected",
        reason,
        detail: error.message,
      }));
      return { accepted: false, verified: false, reason, status: isUnavailable ? 503 : 401 };
    }
    console.warn(JSON.stringify({
      event: "app_check_monitor",
      reason,
      detail: error.message,
    }));
    return { accepted: true, verified: false, reason };
  }
}
