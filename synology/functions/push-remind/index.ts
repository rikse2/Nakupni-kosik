// Připomínka nedokončeného nákupu – web push jen autorovi košíku
// Verze pro Synology: kontaktní adresa pro push (VAPID subject) z proměnné VAPID_SUBJECT.
import webpush from "npm:web-push@3.6.7";
import { createClient } from "npm:@supabase/supabase-js@2.45.4";
const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type", "Access-Control-Allow-Methods": "POST, OPTIONS" };
const J = (o: unknown, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { ...cors, "Content-Type": "application/json" } });
const pl = (n: number) => n == 1 ? "položka" : n < 5 ? "položky" : "položek";
const SUBJ = Deno.env.get("VAPID_SUBJECT") || "https://kosik.rikse.cz/";
Deno.serve(async (req) => {
  if (req.method == "OPTIONS") return new Response("ok", { headers: cors });
  const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
  let b: any = {}; try { b = await req.json(); } catch (_) {}
  const send = async (s: any, msg: any) => {
    try { await webpush.sendNotification({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } }, JSON.stringify(msg), { TTL: 6 * 3600, urgency: "normal" }); return true; }
    catch (e: any) { if (e && (e.statusCode == 404 || e.statusCode == 410)) await sb.from("push_subs").delete().eq("endpoint", s.endpoint); console.log("push err", e && e.statusCode, e && e.body); return false; }
  };
  if (b.test) { // zkušební oznámení přihlášenému uživateli
    const tok = (req.headers.get("authorization") || "").replace(/^Bearer /i, "");
    const { data: u } = await sb.auth.getUser(tok);
    if (!u || !u.user) return J({ error: "Nepřihlášen" }, 401);
    const { data: cfg } = await sb.rpc("push_cfg");
    webpush.setVapidDetails(SUBJ, cfg.pub, cfg.priv);
    const { data: subs } = await sb.from("push_subs").select("*").eq("user_id", u.user.id);
    let ok = 0; for (const s of subs || []) if (await send(s, { title: "🛒 Nákupní košík", body: "Zkušební připomínka funguje 👍", url: "./", tag: "test" })) ok++;
    return J({ sent: ok, subs: (subs || []).length });
  }
  const { data: job, error } = await sb.rpc("push_job", { p_key: b.key || "", p_force: !!b.force });
  if (error) return J({ error: error.message }, 403);
  if (!job.due || !job.due.length) return J({ sent: 0, quiet: !!job.quiet });
  webpush.setVapidDetails(SUBJ, job.pub, job.priv);
  let sent = 0;
  for (const l of job.due) {
    const msg = { title: "🛒 " + l.name, body: `Čeká tu ${l.n} ${pl(l.n)}. Nezapomeň dokončit nákup.`, url: "./?l=" + l.id, tag: "remind-" + l.id };
    let any = false; for (const s of l.subs || []) if (await send(s, msg)) any = true;
    if (any) { sent++; await sb.from("shop_lists").update({ reminded_at: new Date().toISOString() }).eq("id", l.id); }
  }
  return J({ sent, due: job.due.length });
});
