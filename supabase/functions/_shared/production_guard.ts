// Structured, privacy-safe request logs. Never record headers, body, credentials, or stack traces.
export function productionGuard(name: string, handler: (request: Request) => Promise<Response>) {
  return async (request: Request): Promise<Response> => {
    const requestId = crypto.randomUUID();
    const start = Date.now();
    let response: Response;
    try {
      response = await handler(request);
    } catch {
      response = Response.json({ error: "Service temporarily unavailable" }, {
        status: 503,
        headers: { "Access-Control-Allow-Origin": "*" }
      });
    }
    const headers = new Headers(response.headers);
    headers.set("X-Request-ID", requestId);
    headers.set("Cache-Control", "no-store");
    if (response.status === 429) headers.set("Retry-After", "3600");
    if (response.status >= 400) console.warn(JSON.stringify({
      event: "edge_request_failed", function: name, requestId, status: response.status,
      elapsedMs: Date.now() - start
    }));
    return new Response(response.body, { status: response.status, headers });
  };
}
