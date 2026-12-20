// POST { purchaseToken, productId, orderId, packageName, playerId } from the Android app after
// every Google Play purchase and each weekly pass renewal. We never trust the app's copy: the
// purchase is fetched again from the Google Play Developer API and only then saved.
//
// Secrets: GOOGLE_SERVICE_ACCOUNT_JSON (a service account key with access to the app in Play
// Console), optional PLAY_PACKAGE_NAME (default com.alinasaienko.pocketpurr).
import { importPKCS8, SignJWT } from "npm:jose@5.9.6";
import { createClient } from "npm:@supabase/supabase-js@2.45.4";

const PACKAGE = Deno.env.get("PLAY_PACKAGE_NAME") ?? "com.alinasaienko.pocketpurr";
const BOX_IDS = ["glow_box", "cubs_box"];
const PASS_IDS = ["glow_pass_weekly", "cubs_pass_weekly"];
// Pet Magic treat packs (consumable)
const TREAT_IDS = ["treats_120", "treats_650", "treats_1400"];
const API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

let token: { value: string; until: number } | null = null;
async function googleToken(): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (token && token.until > now + 60) return token.value;
  const sa = JSON.parse(Deno.env.get("GOOGLE_SERVICE_ACCOUNT_JSON")!);
  const key = await importPKCS8(sa.private_key, "RS256");
  const assertion = await new SignJWT({ scope: "https://www.googleapis.com/auth/androidpublisher" })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(sa.client_email)
    .setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt(now)
    .setExpirationTime(now + 3600)
    .sign(key);
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
  });
  if (!res.ok) throw new Error(`Google token ${res.status}: ${await res.text()}`);
  const j = await res.json();
  token = { value: j.access_token, until: now + (j.expires_in ?? 3600) };
  return token.value;
}

/** Asks Google about a purchase. Null if Google doesn't know it. */
async function fetchPurchase(path: string): Promise<Record<string, any> | null> {
  const res = await fetch(`${API}/${PACKAGE}/purchases/${path}`, {
    headers: { Authorization: `Bearer ${await googleToken()}` },
  });
  if (res.status === 404 || res.status === 400 || res.status === 410) return null;
  if (!res.ok) throw new Error(`Google ${res.status}: ${await res.text()}`);
  return await res.json();
}

const iso = (ms?: string | number | null) => (ms ? new Date(Number(ms)).toISOString() : null);
const isUuid = (s?: string) => !!s && /^[0-9a-f-]{36}$/i.test(s);
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "POST only" }, 405);
  let body: { purchaseToken?: string; productId?: string; orderId?: string; packageName?: string; playerId?: string };
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad json" }, 400);
  }
  const { purchaseToken, productId, playerId } = body;
  if (!purchaseToken || !productId) return json({ error: "purchaseToken or productId missing" }, 400);
  if (body.packageName && body.packageName !== PACKAGE) return json({ error: "unknown app" }, 400);
  const isPass = PASS_IDS.includes(productId);
  if (!isPass && !BOX_IDS.includes(productId) && !TREAT_IDS.includes(productId)) return json({ error: "unknown product" }, 400);

  try {
    const tok = encodeURIComponent(purchaseToken);
    const p = isPass
      ? await fetchPurchase(`subscriptionsv2/tokens/${tok}`)
      : await fetchPurchase(`products/${encodeURIComponent(productId)}/tokens/${tok}`);
    if (!p) return json({ error: "Google doesn't know this purchase" }, 404);

    let orderId: string, purchasedAt: string | null, expiresAt: string | null = null;
    let revokedAt: string | null = null, environment: string, account: string | undefined;
    if (isPass) {
      const item = (p.lineItems ?? []).find((l: any) => l.productId === productId);
      if (!item) return json({ error: "product doesn't match" }, 404);
      // latestOrderId is the newest renewal; the app may report an older week, keep its order id
      // when it belongs to this subscription.
      const latest: string = item.latestSuccessfulOrderId ?? p.latestOrderId;
      const base = latest?.split("..")[0];
      orderId = body.orderId && base && body.orderId.split("..")[0] === base ? body.orderId : latest;
      purchasedAt = p.startTime ?? null;
      expiresAt = orderId === latest ? item.expiryTime ?? null : null;
      environment = p.testPurchase ? "Test" : "Production";
      account = p.externalAccountIdentifiers?.obfuscatedExternalAccountId;
    } else {
      orderId = p.orderId;
      purchasedAt = iso(p.purchaseTimeMillis);
      if (p.purchaseState === 1) revokedAt = new Date().toISOString(); // canceled / refunded
      environment = p.purchaseType === 0 ? "Test" : "Production";
      account = p.obfuscatedExternalAccountId;
    }
    if (!orderId) return json({ error: "no order id yet" }, 404);

    const player = isUuid(playerId) ? playerId!.toLowerCase() : isUuid(account) ? account!.toLowerCase() : null;
    if (player) await db.from("players").upsert({ id: player, last_seen_at: new Date().toISOString() });

    const row = {
      transaction_id: orderId,
      original_transaction_id: orderId.split("..")[0],
      player_id: player,
      product_id: productId,
      kind: isPass ? "pass" : TREAT_IDS.includes(productId) ? "treats" : "box",
      quantity: isPass ? 1 : p.quantity ?? 1,
      purchased_at: purchasedAt ?? new Date().toISOString(),
      expires_at: expiresAt,
      revoked_at: revokedAt,
      environment,
      storefront: p.regionCode ?? null,
      price_milli: null,
      currency: null,
      raw: p,
      store: "google_play",
      purchase_token: purchaseToken,
      updated_at: new Date().toISOString(),
    };
    const { error } = await db.from("purchases").upsert(row);
    if (error) throw new Error(error.message);
    return json({ ok: true, kind: row.kind, revoked: !!row.revoked_at, expires: row.expires_at });
  } catch (e) {
    console.error(e);
    return json({ error: "try again later" }, 502);
  }
});
