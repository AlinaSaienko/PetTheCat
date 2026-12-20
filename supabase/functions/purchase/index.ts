// ---- App Store Server API (same block in both functions, so each deploys as one file) ----
import { importPKCS8, SignJWT } from "npm:jose@5.9.6";
import { createClient } from "npm:@supabase/supabase-js@2.45.4";

const BUNDLE_ID = Deno.env.get("APP_BUNDLE_ID") ?? "com.alinasaienko.PetTheCat";
// Each paid series sells a box and a weekly pass (Glow Fluff, Wild Cubs …).
const BOX_IDS = ["com.alinasaienko.PetTheCat.glowbox", "com.alinasaienko.PetTheCat.cubsbox"];
const PASS_IDS = ["com.alinasaienko.PetTheCat.glowpass.weekly", "com.alinasaienko.PetTheCat.cubspass.weekly"];
// Pet Magic treat packs (consumable)
const TREAT_IDS = ["com.alinasaienko.PetTheCat.treats120", "com.alinasaienko.PetTheCat.treats650", "com.alinasaienko.PetTheCat.treats1400"];

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

/** Reads the payload of an Apple JWS without checking it (we re-fetch it from Apple instead). */
function peek(jws: string): Record<string, any> {
  const part = jws.split(".")[1] ?? "";
  const b64 = part.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(part.length / 4) * 4, "=");
  return JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(b64), (c) => c.charCodeAt(0))));
}

let token: { value: string; until: number } | null = null;
async function appleToken(): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (token && token.until > now + 60) return token.value;
  const key = await importPKCS8(Deno.env.get("APP_STORE_PRIVATE_KEY")!.replace(/\\n/g, "\n"), "ES256");
  const value = await new SignJWT({ bid: BUNDLE_ID })
    .setProtectedHeader({ alg: "ES256", kid: Deno.env.get("APP_STORE_KEY_ID")!, typ: "JWT" })
    .setIssuer(Deno.env.get("APP_STORE_ISSUER_ID")!)
    .setIssuedAt(now)
    .setExpirationTime(now + 20 * 60)
    .setAudience("appstoreconnect-v1")
    .sign(key);
  token = { value, until: now + 20 * 60 };
  return value;
}

/** Asks Apple for a transaction (production first, then sandbox). Null if Apple doesn't know it. */
async function fetchTransaction(id: string, hint?: string): Promise<Record<string, any> | null> {
  const hosts = hint === "Sandbox" || hint === "Xcode"
    ? ["https://api.storekit-sandbox.itunes.apple.com"]
    : ["https://api.storekit.itunes.apple.com", "https://api.storekit-sandbox.itunes.apple.com"];
  for (const host of hosts) {
    const res = await fetch(`${host}/inApps/v1/transactions/${encodeURIComponent(id)}`, {
      headers: { Authorization: `Bearer ${await appleToken()}` },
    });
    if (res.status === 404) continue;
    if (!res.ok) throw new Error(`Apple ${res.status}: ${await res.text()}`);
    const tx = peek((await res.json()).signedTransactionInfo);
    return tx.bundleId === BUNDLE_ID ? tx : null;
  }
  return null;
}

const iso = (ms?: number) => (ms ? new Date(ms).toISOString() : null);
const isUuid = (s?: string) => !!s && /^[0-9a-f-]{36}$/i.test(s);

/** Saves a transaction Apple confirmed. */
async function savePurchase(tx: Record<string, any>, playerId?: string) {
  const player = isUuid(playerId) ? playerId!.toLowerCase() : isUuid(tx.appAccountToken) ? tx.appAccountToken.toLowerCase() : null;
  if (player) {
    await db.from("players").upsert({ id: player, last_seen_at: new Date().toISOString() });
  }
  const row = {
    transaction_id: String(tx.transactionId),
    original_transaction_id: String(tx.originalTransactionId),
    player_id: player,
    product_id: tx.productId,
    kind: PASS_IDS.includes(tx.productId) ? "pass" : TREAT_IDS.includes(tx.productId) ? "treats" : "box",
    quantity: tx.quantity ?? 1,
    purchased_at: iso(tx.purchaseDate),
    expires_at: iso(tx.expiresDate),
    revoked_at: iso(tx.revocationDate),
    environment: tx.environment,
    storefront: tx.storefront ?? null,
    price_milli: tx.price ?? null,
    currency: tx.currency ?? null,
    raw: tx,
    updated_at: new Date().toISOString(),
  };
  const { error } = await db.from("purchases").upsert(row);
  if (error) throw new Error(error.message);
  return row;
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
// ---- end of shared block ----

// POST { signedTransaction, playerId } from the app after every StoreKit transaction.
// We never trust the app's copy: the transaction is fetched again from Apple and only then saved.
Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "POST only" }, 405);
  let body: { signedTransaction?: string; playerId?: string };
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad json" }, 400);
  }
  if (!body.signedTransaction) return json({ error: "signedTransaction missing" }, 400);
  let claimed: Record<string, any>;
  try {
    claimed = peek(body.signedTransaction);
  } catch {
    return json({ error: "not a transaction" }, 400);
  }
  if (![...BOX_IDS, ...PASS_IDS, ...TREAT_IDS].includes(claimed.productId)) return json({ error: "unknown product" }, 400);
  try {
    const tx = await fetchTransaction(String(claimed.transactionId), claimed.environment);
    if (!tx) return json({ error: "Apple doesn't know this transaction" }, 404);
    const row = await savePurchase(tx, body.playerId);
    return json({ ok: true, kind: row.kind, revoked: !!row.revoked_at, expires: row.expires_at });
  } catch (e) {
    console.error(e);
    return json({ error: "try again later" }, 502);
  }
});
