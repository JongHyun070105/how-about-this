export const SECURITY_HEADERS = {
  "X-Content-Type-Options": "nosniff",
  "X-Frame-Options": "DENY",
  "Strict-Transport-Security": "max-age=31536000; includeSubDomains; preload",
  "Referrer-Policy": "strict-origin-when-cross-origin",
  "Content-Security-Policy": "default-src 'none'; frame-ancestors 'none';",
};

export const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Firebase-AppCheck",
  "Access-Control-Max-Age": "86400",
  ...SECURITY_HEADERS,
};

export class JwtConfigError extends Error {
  constructor(message) {
    super(message);
    this.name = "JwtConfigError";
  }
}

export function jsonResponse(data, status = 200, headers = {}) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", ...headers },
  });
}

function timingSafeEqual(a, b) {
  if (typeof a !== "string" || typeof b !== "string" || a.length !== b.length) {
    return false;
  }
  let result = 0;
  for (let i = 0; i < a.length; i++) {
    result |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return result === 0;
}

export async function generateJWT(payload, secret, expiresIn) {
  const header = { alg: "HS256", typ: "JWT" };
  const now = Math.floor(Date.now() / 1000);
  const jwtPayload = { ...payload, iat: now, exp: now + expiresIn, iss: "reviewai-api", aud: "reviewai-app" };
  const encodedHeader = base64urlEncode(JSON.stringify(header));
  const encodedPayload = base64urlEncode(JSON.stringify(jwtPayload));
  const message = `${encodedHeader}.${encodedPayload}`;
  const signature = await sign(message, secret);
  return `${message}.${signature}`;
}

export async function verifyJWT(token, secret, { expectedType } = {}) {
  const parts = token.split(".");
  if (parts.length !== 3) throw new Error("Invalid token format");
  const [encodedHeader, encodedPayload, signature] = parts;
  let header;
  try {
    header = JSON.parse(base64urlDecode(encodedHeader));
  } catch {
    throw new Error("Invalid token header");
  }
  if (header.alg !== "HS256" || header.typ !== "JWT") throw new Error("Invalid token header");
  const message = `${encodedHeader}.${encodedPayload}`;
  const expectedSignature = await sign(message, secret);
  if (!timingSafeEqual(signature, expectedSignature)) throw new Error("Invalid signature");
  let payload;
  try {
    payload = JSON.parse(base64urlDecode(encodedPayload));
  } catch {
    throw new Error("Invalid token payload");
  }
  const now = Math.floor(Date.now() / 1000);
  if (!Number.isInteger(payload.exp)) throw new Error("Invalid token expiry");
  if (payload.exp <= now) throw new Error("Token expired");
  if (!Number.isInteger(payload.iat) || payload.iat > now + 60) throw new Error("Invalid token issued time");
  if (payload.iss !== "reviewai-api" || payload.aud !== "reviewai-app") throw new Error("Invalid token claims");
  const isLegacyAccessToken = expectedType === "access" && payload.type === undefined;
  if (expectedType && payload.type !== expectedType && !isLegacyAccessToken) {
    throw new Error("Invalid token type");
  }
  return payload;
}

export function isVersionAtLeast(version, minimum) {
  const parse = (value) => {
    if (typeof value !== "string" || !/^\d+\.\d+\.\d+$/.test(value)) return null;
    return value.split(".").map(Number);
  };
  const current = parse(version);
  const required = parse(minimum);
  if (!current || !required) return false;
  for (let index = 0; index < 3; index++) {
    if (current[index] !== required[index]) return current[index] > required[index];
  }
  return true;
}

const encoder = new TextEncoder();
const decoder = new TextDecoder();

export function isTimeoutError(error) {
  return error?.name === "TimeoutError" || error?.name === "AbortError";
}
// One key per isolate: bounded retention, including when a deployment rotates secrets.
// Cache the in-flight import as well so concurrent requests share the same work.
let signingKeySecret;
let signingKeyPromise;

function getSigningKey(secret) {
  if (typeof secret !== "string" || secret.length === 0) {
    throw new JwtConfigError("JWT secret is not configured");
  }
  if (signingKeyPromise && signingKeySecret === secret) return signingKeyPromise;
  const pending = crypto.subtle.importKey("raw", encoder.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  signingKeySecret = secret;
  signingKeyPromise = pending;
  pending.catch(() => {
    if (signingKeyPromise === pending) {
      signingKeyPromise = undefined;
      signingKeySecret = undefined;
    }
  });
  return pending;
}

async function sign(message, secret) {
  const key = await getSigningKey(secret);
  const signature = await crypto.subtle.sign("HMAC", key, encoder.encode(message));
  return base64urlEncode(new Uint8Array(signature));
}

function base64urlEncode(data) {
  const bytes = typeof data === "string" ? encoder.encode(data) : data;
  let binary = "";
  for (let offset = 0; offset < bytes.length; offset += 0x8000) {
    binary += String.fromCharCode(...bytes.subarray(offset, offset + 0x8000));
  }
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=/g, "");
}

function base64urlDecode(str) {
  str = str.replace(/-/g, "+").replace(/_/g, "/");
  while (str.length % 4) str += "=";
  const binary = atob(str);
  const bytes = Uint8Array.from(binary, (character) => character.charCodeAt(0));
  return decoder.decode(bytes);
}

export async function sha256Hash(text) {
  const data = encoder.encode(text);
  const hash = await crypto.subtle.digest("SHA-256", data);
  return Array.from(new Uint8Array(hash)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

export function generateUUID() {
  return crypto.randomUUID();
}

export function normalizeClientIp(rawIp) {
  if (typeof rawIp !== "string") return "unknown";
  const trimmed = rawIp.trim().toLowerCase();
  if (!trimmed) return "unknown";
  if (!trimmed.includes(":")) return trimmed;

  // Strip optional zone ID (e.g., %eth0)
  const ip = trimmed.split("%", 1)[0];

  // Expand IPv4-mapped IPv6 suffix (e.g., ::ffff:192.0.2.1 -> ::ffff:c000:0201)
  let working = ip;
  const lastColon = working.lastIndexOf(":");
  if (lastColon !== -1 && working.slice(lastColon + 1).includes(".")) {
    const ipv4Parts = working.slice(lastColon + 1).split(".").map(Number);
    if (ipv4Parts.length === 4 && ipv4Parts.every((n) => Number.isInteger(n) && n >= 0 && n <= 255)) {
      const hi = ((ipv4Parts[0] << 8) | ipv4Parts[1]).toString(16);
      const lo = ((ipv4Parts[2] << 8) | ipv4Parts[3]).toString(16);
      working = `${working.slice(0, lastColon + 1)}${hi}:${lo}`;
    } else {
      return ip;
    }
  }

  const halves = working.split("::");
  if (halves.length > 2) return ip;

  const left = halves[0] ? halves[0].split(":") : [];
  const right = halves.length === 2 && halves[1] ? halves[1].split(":") : [];
  const missing = 8 - (left.length + right.length);
  if ((halves.length === 1 && left.length !== 8) || (halves.length === 2 && missing < 0)) {
    return ip;
  }

  const groups = halves.length === 2
    ? [...left, ...Array(missing).fill("0"), ...right]
    : left;
  if (groups.length !== 8 || !groups.every((g) => /^[0-9a-f]{1,4}$/.test(g))) {
    return ip;
  }

  // IPv4-mapped addresses (::ffff:0:0/96) collapse to canonical IPv4 so both forms share one key
  const numericGroups = groups.map((g) => parseInt(g, 16));
  if (
    numericGroups[0] === 0 && numericGroups[1] === 0 && numericGroups[2] === 0 &&
    numericGroups[3] === 0 && numericGroups[4] === 0 && numericGroups[5] === 0xffff
  ) {
    return `${numericGroups[6] >> 8}.${numericGroups[6] & 0xff}.${numericGroups[7] >> 8}.${numericGroups[7] & 0xff}`;
  }

  // Collapse standard IPv6 addresses to their /64 prefix to prevent interface-ID rotation
  const prefix = groups.slice(0, 4).map((g) => g.padStart(4, "0")).join(":");
  return `${prefix}::/64`;
}

export async function checkRateLimit(env, clientId, policy) {
  const objectName = `${policy.bucket}:${clientId}`;
  const id = env.RATE_LIMITER.idFromName(objectName);
  const stub = env.RATE_LIMITER.get(id);
  const response = await stub.fetch("https://rate-limiter.internal/check", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ limit: policy.limit, windowSeconds: policy.windowSeconds }),
  });
  if (response.status !== 200 && response.status !== 429) {
    await response.body?.cancel();
    throw new Error("Rate limiter unavailable");
  }
  return response.json();
}
