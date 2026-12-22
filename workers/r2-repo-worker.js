/**
 * Minimal Cloudflare Worker to serve a Flatstore OSTree repo from an R2 bucket.
 *
 * This is intentionally simple: it serves static bytes only. No execution,
 * no uploads, no auth, no dynamic templating.
 *
 * Expected R2 binding: REPO_BUCKET
 * Route: flatstore.aramcz.is-a.dev/*
 */

export default {
  async fetch(request, env) {
    if (request.method !== "GET" && request.method !== "HEAD") {
      return new Response("Method Not Allowed", { status: 405 });
    }

    const url = new URL(request.url);
    // Map "/" to a small info page if present, otherwise 404.
    let key = url.pathname.replace(/^\/+/, "");
    if (key === "") key = "index.html";

    const object = await env.REPO_BUCKET.get(key);
    if (!object) {
      return new Response("Not found", { status: 404 });
    }

    const headers = new Headers();
    object.writeHttpMetadata(headers);
    headers.set("etag", object.httpEtag);

    // Cache policy: content-addressed objects are immutable; summary/refs change.
    if (key.startsWith("objects/")) {
      headers.set("Cache-Control", "public, max-age=31536000, immutable");
    } else if (key === "summary" || key === "summary.sig" || key.startsWith("refs/")) {
      headers.set("Cache-Control", "public, max-age=60");
    } else {
      headers.set("Cache-Control", "public, max-age=300");
    }

    // Basic content types for common files.
    if (key.endsWith(".flatpakrepo")) headers.set("Content-Type", "text/plain; charset=utf-8");
    if (key.endsWith(".html")) headers.set("Content-Type", "text/html; charset=utf-8");

    if (request.method === "HEAD") {
      return new Response(null, { headers });
    }
    return new Response(object.body, { headers });
  },
};
