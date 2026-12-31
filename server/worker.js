// Key server for Ather, as a Cloudflare Worker. Setup is in README.md.
//
// The script lives here and is only sent to someone with a working key. There is
// nothing to skip in the loader: without a key, the script never reaches the player.

const json = (body, status = 200) => Response.json(body, { status });

async function sha256(text) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// Keys are stored hashed, so reading the storage doesn't reveal them.
const recordName = async (key) => "key:" + (await sha256(key));

// 128 random bits, far too many to guess.
function newKey() {
  const bytes = crypto.getRandomValues(new Uint8Array(16));
  const hex = [...bytes].map((b) => b.toString(16).padStart(2, "0")).join("").toUpperCase();
  return "ATHER-" + hex.match(/.{8}/g).join("-");
}

async function readBody(request) {
  try {
    const body = await request.json();
    return body && typeof body === "object" ? body : {};
  } catch {
    return {};
  }
}

async function redeem(request, env) {
  const { key, device } = await readBody(request);
  if (typeof key !== "string" || key.length > 100 || !/^[0-9a-f]{64}$/.test(device)) {
    return json({ message: "That key isn't valid" }, 400);
  }
  const name = await recordName(key);
  const record = await env.STORE.get(name, "json");
  if (!record) return json({ message: "That key isn't valid" }, 403);
  if (record.expires && Date.now() > record.expires) {
    return json({ message: "That key has expired" }, 403);
  }
  // The first device to use a key owns it. Storage can take about a minute to
  // update worldwide, so two devices at the same moment could both get in once.
  if (record.device && record.device !== device) {
    return json({ message: "That key is in use on another device" }, 403);
  }
  const script = await env.STORE.get("script");
  if (!script) return json({ message: "The script isn't available yet" }, 503);
  if (!record.device) {
    await env.STORE.put(name, JSON.stringify({ ...record, device }));
  }
  return json({ script });
}

async function isAdmin(request, env) {
  if (!env.ADMIN_TOKEN) return false;
  const given = request.headers.get("Authorization") ?? "";
  // Comparing hashes keeps the timing from giving the token away.
  return (await sha256(given)) === (await sha256("Bearer " + env.ADMIN_TOKEN));
}

async function admin(route, request, env) {
  if (route === "PUT /admin/script") {
    const script = await request.text();
    if (!script) return json({ message: "The script is empty" }, 400);
    await env.STORE.put("script", script);
    return json({ saved: script.length });
  }
  const body = await readBody(request);
  if (route === "POST /admin/keys") {
    if (body.days !== undefined && !(body.days > 0)) {
      return json({ message: "days must be above 0" }, 400);
    }
    const key = newKey();
    const expires = body.days ? Date.now() + body.days * 86_400_000 : null;
    await env.STORE.put(await recordName(key), JSON.stringify({ expires, device: null }));
    return json({ key, expires });
  }
  if (route !== "POST /admin/revoke" && route !== "POST /admin/reset-device") {
    return json({ message: "Not found" }, 404);
  }
  const name = await recordName(String(body.key));
  const record = await env.STORE.get(name, "json");
  if (!record) return json({ message: "No such key" }, 404);
  if (route === "POST /admin/revoke") await env.STORE.delete(name);
  else await env.STORE.put(name, JSON.stringify({ ...record, device: null }));
  return json({ done: true });
}

export default {
  async fetch(request, env) {
    const route = `${request.method} ${new URL(request.url).pathname}`;
    if (route === "POST /script") return redeem(request, env);
    if (route.includes(" /admin/")) {
      if (!(await isAdmin(request, env))) return json({ message: "Not allowed" }, 401);
      return admin(route, request, env);
    }
    return json({ message: "Not found" }, 404);
  },
};
