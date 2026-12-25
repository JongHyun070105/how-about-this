import { CORS_HEADERS, isTimeoutError, jsonResponse } from "./utils.js";
import {
  MAX_GEMINI_REQUEST_BYTES,
  RequestValidationError,
  normalizeGeminiRequest,
  readJsonWithLimit,
} from "./requestValidation.js";

const GEMINI_FETCH_TIMEOUT_MS = 30_000;
const PREVALIDATED_ENDPOINTS = new Map([
  ["/prevalidated/generateContent", "generateContent"],
]);

export class GeminiProxyV2 {
  constructor(state, env) {
    this.state = state;
    this.env = env;
  }

  async fetch(request) {
    try {
      const pathname = new URL(request.url).pathname;
      let endpoint;
      let outboundBody;
      let isStreamBody = false;

      if (PREVALIDATED_ENDPOINTS.has(pathname)) {
        endpoint = PREVALIDATED_ENDPOINTS.get(pathname);
        outboundBody = request.body;
        isStreamBody = request.body !== null;
      } else {
        const body = await readJsonWithLimit(request, MAX_GEMINI_REQUEST_BYTES);
        const normalized = normalizeGeminiRequest(body);
        endpoint = normalized.endpoint;
        outboundBody = JSON.stringify(normalized.requestBody);
      }

      const apiKey = this.env.GEMINI_API_KEY;
      if (!apiKey) {
        console.error("GEMINI_API_KEY not found in environment variables");
        return jsonResponse({ error: "API key not configured" }, 500, CORS_HEADERS);
      }

      const geminiUrl = `https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:${endpoint}`;
      console.log(`Calling Gemini API endpoint: ${endpoint}`);

      const response = await fetch(geminiUrl, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": apiKey,
        },
        body: outboundBody,
        ...(isStreamBody ? { duplex: "half" } : {}),
        signal: AbortSignal.timeout(GEMINI_FETCH_TIMEOUT_MS),
      });

      if (!response.ok) {
        await response.body?.cancel();
        const clientStatus = response.status === 401 || response.status === 403 ? 502 : response.status;
        console.error("Gemini API error status:", response.status);
        return jsonResponse({ error: "Gemini API error" }, clientStatus, CORS_HEADERS);
      }

      const responseBody = await response.arrayBuffer();
      return new Response(responseBody, {
        status: 200,
        headers: {
          "Content-Type": "application/json; charset=utf-8",
          ...CORS_HEADERS,
        },
      });
    } catch (error) {
      if (error instanceof RequestValidationError) {
        return jsonResponse({ error: error.message }, error.status, CORS_HEADERS);
      }
      if (isTimeoutError(error)) {
        return jsonResponse({ error: "Gemini API timeout" }, 504, CORS_HEADERS);
      }
      console.error("Durable Object error:", error);
      return jsonResponse({ error: "Internal server error" }, 500, CORS_HEADERS);
    }
  }
}
