import assert from "node:assert/strict";
import test from "node:test";
import { GeminiProxyV2 } from "../src/GeminiProxyV2.js";
import { RateLimiter } from "../src/RateLimiter.js";
import { resetAppCheckJwksCacheForTesting, verifyFirebaseAppCheckToken } from "../src/appCheck.js";
import worker from "../src/index.js";
import { generateJWT, jsonResponse, verifyJWT } from "../src/utils.js";
import { handleConfig, handleFoodInsight, handleKakaoLocalProxy, handleTokenGeneration, handleTokenRefresh, handleWeatherProxy } from "../src/handlers.js";
import { normalizeGeminiRequest } from "../src/requestValidation.js";

const SECRET = "hardening-test-secret-not-a-credential";
const limitRequest = () => new Request("https://limiter.test/", {
  method: "POST",
  body: JSON.stringify({ limit: 2, windowSeconds: 60 }),
});

function memoryStorage() {
  const values = new Map();
  const alarms = [];
  const storage = {
    get: async (key) => structuredClone(values.get(key)),
    put: async (key, value) => values.set(key, structuredClone(value)),
    setAlarm: async (time) => alarms.push(time),
    deleteAll: async () => values.clear(),
    transaction: async (callback) => callback(storage),
  };
  return { storage, values, alarms };
}

test("JWT concurrent signing shares key import and isolates rotated secrets", async (t) => {
  const originalImport = crypto.subtle.importKey.bind(crypto.subtle);
  let imports = 0;
  t.mock.method(crypto.subtle, "importKey", (...args) => {
    imports++;
    return originalImport(...args);
  });
  const tokens = await Promise.all(Array.from({ length: 20 }, () =>
    generateJWT({ type: "access", deviceId: "one" }, SECRET, 60)));
  for (const token of tokens) {
    assert.equal((await verifyJWT(token, SECRET, { expectedType: "access" })).deviceId, "one");
  }
  assert.equal(imports, 1);
  const rotated = await generateJWT({ type: "access" }, `${SECRET}-rotated`, 60);
  await assert.rejects(verifyJWT(rotated, SECRET), /Invalid signature/);
  assert.equal((await verifyJWT(rotated, `${SECRET}-rotated`)).type, "access");
});

test("JWT payloads preserve Unicode through UTF-8 base64url encoding", async () => {
  const deviceId = "设备🔑";
  const token = await generateJWT({ type: "access", deviceId }, SECRET, 60);

  assert.equal(
    (await verifyJWT(token, SECRET, { expectedType: "access" })).deviceId,
    deviceId,
  );
});

test("failed key import is retried rather than cached permanently", async (t) => {
  const originalImport = crypto.subtle.importKey.bind(crypto.subtle);
  let imports = 0;
  t.mock.method(crypto.subtle, "importKey", (...args) => {
    imports++;
    if (imports === 1) return Promise.reject(new Error("transient import failure"));
    return originalImport(...args);
  });
  const secret = `${SECRET}-retry`;
  await assert.rejects(generateJWT({}, secret, 60), /transient import failure/);
  assert.ok(await generateJWT({}, secret, 60));
  assert.equal(imports, 2);
});

test("rate limiter schedules cleanup once per window and preserves its limit", async (t) => {
  let now = 1_000_000;
  t.mock.method(Date, "now", () => now);
  const { storage, alarms } = memoryStorage();
  const limiter = new RateLimiter({ storage });
  assert.equal((await limiter.fetch(limitRequest())).status, 200);
  assert.equal((await limiter.fetch(limitRequest())).status, 200);
  assert.equal((await limiter.fetch(limitRequest())).status, 429);
  assert.deepEqual(alarms, [1_060_000]);
  now = 1_060_000;
  assert.equal((await limiter.fetch(limitRequest())).status, 200);
  assert.deepEqual(alarms, [1_060_000, 1_120_000]);
});

test("a delayed alarm cannot erase a newer active rate-limit window", async (t) => {
  let now = 1_000_000;
  t.mock.method(Date, "now", () => now);
  const { storage, values, alarms } = memoryStorage();
  const limiter = new RateLimiter({ storage });
  await limiter.fetch(limitRequest());
  now = 1_060_001;
  await limiter.fetch(limitRequest());
  await limiter.alarm();
  assert.equal(values.get("fixed-window")?.count, 1);
  assert.equal(alarms.at(-1), 1_120_001);
  await limiter.fetch(limitRequest());
  assert.equal((await limiter.fetch(limitRequest())).status, 429);
  now = 1_120_001;
  await limiter.alarm();
  assert.equal(values.size, 0);
});

test("Kakao rejects category cache-key delimiters before accessing cache/upstream", async () => {
  const token = await generateJWT({ type: "access", deviceId: "one", deviceHash: "one" }, SECRET, 60);
  for (const category of ["FD6#ignored", "FD6&x=1", "X".repeat(1000), "XYZ", " "]) {
    const url = new URL("https://worker.test/api/kakao-local?query=pizza&x=127&y=37");
    url.searchParams.set("category_group_code", category);
    const response = await handleKakaoLocalProxy(new Request(url, {
      headers: { Authorization: `Bearer ${token}` },
    }), { JWT_SECRET: SECRET });
    assert.equal(response.status, 400, category);
  }
});

test("weather sends validated numeric coordinates consistently to cache and upstream", async (t) => {
  const token = await generateJWT({ type: "access" }, SECRET, 60);
  let cacheUrl;
  let upstreamUrl;
  const originalCaches = Object.getOwnPropertyDescriptor(globalThis, "caches");
  t.after(() => {
    if (originalCaches) Object.defineProperty(globalThis, "caches", originalCaches);
    else delete globalThis.caches;
  });
  globalThis.caches = { default: {
    match: async (request) => { cacheUrl = request.url; },
    put: async () => {},
  } };
  t.mock.method(globalThis, "fetch", async (url) => {
    upstreamUrl = new URL(url);
    return new Response(JSON.stringify({ weather: [] }));
  });
  const response = await handleWeatherProxy(new Request("https://worker.test/weather?lat=0x25&lon=1e2", {
    headers: { Authorization: `Bearer ${token}` },
  }), { JWT_SECRET: SECRET, OPEN_WEATHER_MAP_API_KEY: "test-key" }, { waitUntil: () => {} });
  assert.equal(response.status, 200);
  assert.equal(upstreamUrl.searchParams.get("lat"), "37");
  assert.equal(upstreamUrl.searchParams.get("lon"), "100");
  assert.equal(new URL(cacheUrl).searchParams.get("lat"), "37.00");
  assert.equal(new URL(cacheUrl).searchParams.get("lon"), "100.00");
});

test("Kakao canonicalizes numeric aliases while preserving valid category and query", async (t) => {
  const token = await generateJWT({ type: "access", deviceId: "one", deviceHash: "one" }, SECRET, 60);
  let cacheUrl;
  let upstreamUrl;
  const originalCaches = Object.getOwnPropertyDescriptor(globalThis, "caches");
  t.after(() => {
    if (originalCaches) Object.defineProperty(globalThis, "caches", originalCaches);
    else delete globalThis.caches;
  });
  globalThis.caches = { default: {
    match: async (request) => { cacheUrl = new URL(request.url); },
    put: async () => {},
  } };
  t.mock.method(globalThis, "fetch", async (url) => {
    upstreamUrl = new URL(url);
    return new Response(JSON.stringify({ documents: [] }));
  });
  const url = new URL("https://worker.test/api/kakao-local?x=0x7f&y=3.7e1&radius=1e3&page=0x1&size=1.5e1&category_group_code=FD6");
  url.searchParams.set("query", "피자 & 치킨#맛집");
  const response = await handleKakaoLocalProxy(new Request(url, {
    headers: { Authorization: `Bearer ${token}` },
  }), { JWT_SECRET: SECRET, KAKAO_API_KEY: "test-key" }, { waitUntil: () => {} });
  assert.equal(response.status, 200);
  assert.deepEqual(Object.fromEntries(upstreamUrl.searchParams), {
    query: "피자 & 치킨#맛집", x: "127", y: "37", radius: "1000",
    page: "1", size: "15", sort: "distance", category_group_code: "FD6",
  });
  assert.equal(cacheUrl.searchParams.get("q"), "피자 & 치킨#맛집");
  assert.equal(cacheUrl.searchParams.get("r"), "1000");
  assert.equal(cacheUrl.searchParams.get("p"), "1");
  assert.equal(cacheUrl.searchParams.get("c"), "FD6");
});

test("food insight rejects access tokens without deviceHash to isolate cache keys", async () => {
  const token = await generateJWT({ type: "access", deviceId: "one" }, SECRET, 60);
  const response = await handleFoodInsight(new Request("https://worker.test/api/food-insight", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ categoryFrequency: {}, topFoods: [] }),
  }), { JWT_SECRET: SECRET }, { waitUntil: () => {} });

  assert.equal(response.status, 401);
  assert.equal((await response.json()).error, "Invalid token payload");
});

test("upstream proxy requests attach AbortSignal and map timeouts to 504", async (t) => {
  const token = await generateJWT({ type: "access", deviceId: "one", deviceHash: "hash-1" }, SECRET, 60);
  const originalCaches = Object.getOwnPropertyDescriptor(globalThis, "caches");
  t.after(() => {
    if (originalCaches) Object.defineProperty(globalThis, "caches", originalCaches);
    else delete globalThis.caches;
  });
  globalThis.caches = { default: { match: async () => undefined, put: async () => {} } };

  let seenSignals = 0;
  t.mock.method(globalThis, "fetch", async (_url, options) => {
    if (options?.signal instanceof AbortSignal) seenSignals += 1;
    throw new DOMException("The operation was aborted due to timeout", "TimeoutError");
  });

  const kakaoRes = await handleKakaoLocalProxy(
    new Request("https://worker.test/api/kakao-local?query=pizza&x=127&y=37", {
      headers: { Authorization: `Bearer ${token}` },
    }),
    { JWT_SECRET: SECRET, KAKAO_API_KEY: "test-key" },
    { waitUntil: () => {} },
  );
  assert.equal(kakaoRes.status, 504);

  const weatherRes = await handleWeatherProxy(
    new Request("https://worker.test/weather?lat=37.5&lon=127.0", {
      headers: { Authorization: `Bearer ${token}` },
    }),
    { JWT_SECRET: SECRET, OPEN_WEATHER_MAP_API_KEY: "test-key" },
    { waitUntil: () => {} },
  );
  assert.equal(weatherRes.status, 504);

  const geminiProxy = new GeminiProxyV2({}, { GEMINI_API_KEY: "test-key" });
  const geminiRes = await geminiProxy.fetch(new Request("https://worker.test/", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      endpoint: "generateContent",
      requestBody: { contents: [{ parts: [{ text: "hello" }] }] },
    }),
  }));
  assert.equal(geminiRes.status, 504);
  assert.equal(seenSignals, 3);
});

test("jsonResponse advertises UTF-8 charset for non-ASCII JSON payloads", async () => {
  const response = jsonResponse({ insight: "따뜻한 국밥 한 그릇 어떠세요?" });
  assert.equal(response.headers.get("Content-Type"), "application/json; charset=utf-8");
  assert.deepEqual(await response.json(), { insight: "따뜻한 국밥 한 그릇 어떠세요?" });
});

test("worker returns 503 JSON with CORS headers when rate limiter is unavailable", async () => {
  const failingEnv = {
    RATE_LIMITER: {
      idFromName: (name) => name,
      get: () => ({
        fetch: async () => new Response("down", { status: 500 }),
      }),
    },
  };

  const response = await worker.fetch(
    new Request("https://worker.test/health", { method: "GET" }),
    failingEnv,
    { waitUntil: () => {} },
  );

  assert.equal(response.status, 503);
  assert.equal(response.headers.get("Access-Control-Allow-Origin"), "*");
  assert.equal(response.headers.get("Content-Type"), "application/json; charset=utf-8");
  assert.deepEqual(await response.json(), { error: "Service temporarily unavailable" });
});

function encodeBase64Url(value) {
  const bytes = typeof value === "string" ? new TextEncoder().encode(value) : value;
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function createSignedAppCheckToken({ kid, privateKey, projectNumber, appId, nowSeconds }) {
  const header = encodeBase64Url(JSON.stringify({ alg: "RS256", typ: "JWT", kid }));
  const payload = encodeBase64Url(JSON.stringify({
    iss: `https://firebaseappcheck.googleapis.com/${projectNumber}`,
    aud: [`projects/${projectNumber}`],
    sub: appId,
    iat: nowSeconds - 10,
    exp: nowSeconds + 300,
  }));
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    privateKey,
    new TextEncoder().encode(`${header}.${payload}`),
  );
  return `${header}.${payload}.${encodeBase64Url(new Uint8Array(signature))}`;
}

test("App Check JWKS refreshes on rotated kid after cooldown and throttles forged unknown kids", async (t) => {
  resetAppCheckJwksCacheForTesting();
  t.after(() => resetAppCheckJwksCacheForTesting());

  const pair1 = await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" },
    true,
    ["sign", "verify"],
  );
  const pair2 = await crypto.subtle.generateKey(
    { name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" },
    true,
    ["sign", "verify"],
  );
  const jwk1 = { ...(await crypto.subtle.exportKey("jwk", pair1.publicKey)), kid: "kid-1", kty: "RSA" };
  const jwk2 = { ...(await crypto.subtle.exportKey("jwk", pair2.publicKey)), kid: "kid-2", kty: "RSA" };

  let nowMs = 1_700_000_000_000;
  t.mock.method(Date, "now", () => nowMs);

  let jwksFetches = 0;
  t.mock.method(globalThis, "fetch", async () => {
    jwksFetches++;
    const keys = jwksFetches === 1 ? [jwk1] : [jwk1, jwk2];
    return new Response(JSON.stringify({ keys }), {
      status: 200,
      headers: { "Content-Type": "application/json", "Cache-Control": "public, max-age=3600" },
    });
  });

  const env = { FIREBASE_PROJECT_NUMBER: "123456789", FIREBASE_APP_IDS: "1:123456789:android:abc" };
  const token1 = await createSignedAppCheckToken({
    kid: "kid-1",
    privateKey: pair1.privateKey,
    projectNumber: "123456789",
    appId: "1:123456789:android:abc",
    nowSeconds: Math.floor(nowMs / 1000),
  });

  // Concurrent initial requests share a single JWKS fetch
  const initialResults = await Promise.all([
    verifyFirebaseAppCheckToken(token1, env),
    verifyFirebaseAppCheckToken(token1, env),
  ]);
  assert.equal(initialResults[0].sub, "1:123456789:android:abc");
  assert.equal(jwksFetches, 1);

  // Immediately forged unknown kid is throttled by cooldown (no extra fetch)
  const token2 = await createSignedAppCheckToken({
    kid: "kid-2",
    privateKey: pair2.privateKey,
    projectNumber: "123456789",
    appId: "1:123456789:android:abc",
    nowSeconds: Math.floor(nowMs / 1000),
  });
  await assert.rejects(verifyFirebaseAppCheckToken(token2, env), /Unknown App Check key/);
  assert.equal(jwksFetches, 1);

  // After 60s cooldown, rotated kid triggers a single forced JWKS refresh and succeeds
  nowMs += 61_000;
  const rotatedResult = await verifyFirebaseAppCheckToken(token2, env);
  assert.equal(rotatedResult.sub, "1:123456789:android:abc");
  assert.equal(jwksFetches, 2);

  // Failed forced refresh still enforces cooldown so unknown kids cannot amplify outages
  nowMs += 61_000;
  let failedRefreshAttempts = 0;
  t.mock.method(globalThis, "fetch", async () => {
    failedRefreshAttempts++;
    return new Response("upstream error", { status: 503 });
  });
  const token3 = await createSignedAppCheckToken({
    kid: "kid-3",
    privateKey: pair2.privateKey,
    projectNumber: "123456789",
    appId: "1:123456789:android:abc",
    nowSeconds: Math.floor(nowMs / 1000),
  });
  await assert.rejects(verifyFirebaseAppCheckToken(token3, env), /App Check keys unavailable/);
  assert.equal(failedRefreshAttempts, 1);

  await assert.rejects(verifyFirebaseAppCheckToken(token3, env), /Unknown App Check key/);
  assert.equal(failedRefreshAttempts, 1);
});

test("handleTokenRefresh does not mask invalid server App Check configuration as 401", async () => {
  await assert.rejects(
    handleTokenRefresh(
      new Request("https://worker.test/api/auth/refresh", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ refreshToken: "any-token" }),
      }),
      { APP_CHECK_ENFORCEMENT: "invalid-mode", JWT_SECRET: SECRET },
    ),
    /Invalid App Check enforcement mode/,
  );
});

test("handleTokenRefresh does not inherit verified attestation without fresh App Check and sets no-store headers", async () => {
  const refreshToken = await generateJWT(
    {
      deviceId: "device-1",
      deviceHash: "hash-1",
      appId: "1:123456789:android:abc",
      attestation: "verified",
      type: "refresh",
    },
    SECRET,
    3600,
  );

  const refreshRes = await handleTokenRefresh(
    new Request("https://worker.test/api/auth/refresh", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ refreshToken }),
    }),
    { APP_CHECK_ENFORCEMENT: "monitor", JWT_SECRET: SECRET },
  );
  assert.equal(refreshRes.status, 200);
  assert.equal(refreshRes.headers.get("Cache-Control"), "no-store");
  assert.equal(refreshRes.headers.get("Pragma"), "no-cache");

  const { accessToken } = await refreshRes.json();
  const payload = await verifyJWT(accessToken, SECRET, { expectedType: "access" });
  assert.equal(payload.attestation, "unverified");
  assert.equal(payload.appId, undefined);

  const tokenRes = await handleTokenGeneration(
    new Request("https://worker.test/api/auth/token", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ deviceId: "device-1", appVersion: "1.15.0", deviceInfo: "android" }),
    }),
    { APP_CHECK_ENFORCEMENT: "off", JWT_SECRET: SECRET, MIN_APP_VERSION: "1.0.0" },
  );
  assert.equal(tokenRes.status, 200);
  assert.equal(tokenRes.headers.get("Cache-Control"), "no-store");

  const configRes = handleConfig({});
  assert.equal(configRes.status, 200);
  assert.equal(configRes.headers.get("Cache-Control"), "no-store");
});

test("normalizeGeminiRequest rejects non-integer topK and invalid base64 image payloads", () => {
  assert.throws(
    () => normalizeGeminiRequest({
      endpoint: "generateContent",
      requestBody: {
        contents: [{ parts: [{ text: "hello" }] }],
        generationConfig: { topK: 10.5 },
      },
    }),
    /topK must be an integer/,
  );

  assert.throws(
    () => normalizeGeminiRequest({
      endpoint: "generateContent",
      requestBody: {
        contents: [{ parts: [{ inline_data: { mime_type: "image/jpeg", data: "not valid base64!!!" } }] }],
      },
    }),
    /valid base64/,
  );
});
