import { CORS_HEADERS, jsonResponse, checkRateLimit, normalizeClientIp } from "./utils.js";
import {
  handleTokenGeneration,
  handleTokenRefresh,
  handleGeminiProxy,
  handleKakaoLocalProxy,
  handleConfig,
  handleServerTime,
  handleWeatherProxy,
  handleFoodInsight,
} from "./handlers.js";

export { GeminiProxyV2 } from "./GeminiProxyV2.js";
export { RateLimiter } from "./RateLimiter.js";

function rateLimitPolicy(path) {
  if (path === "/api/auth/token") return { bucket: "auth-token", limit: 10, windowSeconds: 15 * 60 };
  if (path === "/api/auth/refresh") return { bucket: "auth-refresh", limit: 30, windowSeconds: 15 * 60 };
  if (path === "/api/gemini-proxy" || path === "/api/food-insight") {
    return { bucket: "ai", limit: 40, windowSeconds: 15 * 60 };
  }
  return { bucket: "api", limit: 100, windowSeconds: 15 * 60 };
}

export default {
  async fetch(request, env, ctx) {
    if (request.method === "OPTIONS") {
      return new Response(null, { headers: CORS_HEADERS });
    }

    const url = new URL(request.url);
    const path = url.pathname;

    const clientId = normalizeClientIp(request.headers.get("CF-Connecting-IP") || "unknown");
    let rateLimit;
    try {
      rateLimit = await checkRateLimit(env, clientId, rateLimitPolicy(path));
    } catch (error) {
      console.error("Rate limiter error:", error);
      return jsonResponse({ error: "Service temporarily unavailable" }, 503, CORS_HEADERS);
    }

    if (!rateLimit.allowed) {
      return jsonResponse(
        { error: "Too many requests", message: "Rate limit exceeded. Please try again later." },
        429,
        { ...CORS_HEADERS, "Retry-After": String(rateLimit.retryAfter) }
      );
    }

    try {
      if (path === "/health" && request.method === "GET") {
        return jsonResponse({ status: "OK", message: "ReviewAI API Proxy Server is running" }, 200, CORS_HEADERS);
      }
      if (path === "/api/auth/token" && request.method === "POST") return await handleTokenGeneration(request, env);
      if (path === "/api/auth/refresh" && request.method === "POST") return await handleTokenRefresh(request, env);
      if (path === "/api/gemini-proxy" && request.method === "POST") return await handleGeminiProxy(request, env);
      if (path === "/api/kakao-local" && request.method === "GET") return await handleKakaoLocalProxy(request, env, ctx);
      if (path === "/api/config" && request.method === "GET") return handleConfig(env);
      if (path === "/api/server-time" && request.method === "GET") return await handleServerTime(request, env);
      if (path === "/weather" && request.method === "GET") return await handleWeatherProxy(request, env, ctx);
      if (path === "/api/food-insight" && request.method === "POST") return await handleFoodInsight(request, env, ctx);

      return jsonResponse({ error: "Not Found" }, 404, CORS_HEADERS);
    } catch (error) {
      console.error("Worker error:", error);
      return jsonResponse({ error: "Internal server error" }, 500, CORS_HEADERS);
    }
  },
};
