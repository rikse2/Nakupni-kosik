import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, s = 200) =>
  new Response(JSON.stringify(b), { status: s, headers: { ...cors, "Content-Type": "application/json" } });

// Zaznam o prihlaseni/odhlaseni: uspesne (overeno tokenem) i neuspesne, vcetne IP adresy a prohlizece.
// kind: login (vychozi) | logout (rucni odhlaseni) | idle (automaticke odhlaseni po neaktivite)
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Metoda neni povolena." }, 405);
  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });

  let b: any = {};
  try { b = await req.json(); } catch { /* prazdne telo */ }
  const fwd = req.headers.get("x-forwarded-for") || "";
  const ip = (req.headers.get("cf-connecting-ip") || fwd.split(",")[0] || req.headers.get("x-real-ip") || "").trim().slice(0, 64) || null;
  const ua = (req.headers.get("user-agent") || "").slice(0, 300) || null;
  const kind = ["logout", "idle"].includes(b.kind) ? b.kind : "login";

  let row: Record<string, unknown>;
  if (b.success === true) {
    const token = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
    const { data, error } = await admin.auth.getUser(token);
    if (error || !data?.user) return json({ error: "Neplatne prihlaseni." }, 401);
    row = { success: true, kind, user_id: data.user.id, email: data.user.email, ip, user_agent: ua };
  } else {
    const email = String(b.email || "").trim().toLowerCase().slice(0, 200);
    if (ip) {
      const since = new Date(Date.now() - 10 * 60 * 1000).toISOString();
      const { count } = await admin.from("login_events").select("id", { count: "exact", head: true })
        .eq("ip", ip).eq("success", false).gte("created_at", since);
      if ((count || 0) >= 30) return json({ ok: true, skipped: true });
    }
    row = { success: false, kind: "login", email: email || null, ip, user_agent: ua };
  }
  const { error } = await admin.from("login_events").insert(row);
  if (error) return json({ error: error.message }, 500);
  return json({ ok: true });
});
