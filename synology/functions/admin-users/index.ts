import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, s = 200) =>
  new Response(JSON.stringify(b), { status: s, headers: { ...cors, "Content-Type": "application/json" } });

// pravidla hesla (stejná jako v aplikaci): 8+ znaků, velké, malé, číslice, znak, žádné řady 123/abc/aaa
const pwSeq = (p: string) => {
  const t = p.toLowerCase();
  const al = (ch: string) => /[a-z0-9]/.test(ch);
  for (let i = 0; i + 2 < t.length; i++) {
    const a = t.charCodeAt(i), b = t.charCodeAt(i + 1), c = t.charCodeAt(i + 2);
    if (a === b && b === c) return true;
    if (al(t[i]) && al(t[i + 1]) && al(t[i + 2]) && /[a-z]/.test(t[i]) === /[a-z]/.test(t[i + 2]) &&
      ((b - a === 1 && c - b === 1) || (a - b === 1 && b - c === 1))) return true;
  }
  return false;
};
const PW_MSG = "Heslo musí mít aspoň 8 znaků, velké i malé písmeno, číslici a znak (!?#…) a nesmí obsahovat řady jako 123, abc nebo aaa.";
const okPw = (p: unknown) => typeof p === "string" && p.length >= 8 && /\p{Lu}/u.test(p) && /\p{Ll}/u.test(p) && /\d/.test(p) && /[^\p{L}\p{N}\s]/u.test(p) && !pwSeq(p);

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Metoda není povolena." }, 405);

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });
  const token = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
  if (!token) return json({ error: "Nejsi přihlášen(a)." }, 401);
  const { data: who, error: we } = await admin.auth.getUser(token);
  if (we || !who?.user) return json({ error: "Nejsi přihlášen(a)." }, 401);
  const me = who.user.id;
  const { data: prof } = await admin.from("profiles").select("role").eq("id", me).single();
  if (prof?.role !== "admin") return json({ error: "Tuto akci smí provést jen správce." }, 403);

  let b: any = {};
  try { b = await req.json(); } catch { return json({ error: "Neplatný požadavek." }, 400); }
  const okMail = (e: string) => /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(e);

  try {
    switch (b.action) {
      case "list": {
        const { data, error } = await admin.auth.admin.listUsers({ perPage: 1000 });
        if (error) throw error;
        const { data: profs } = await admin.from("profiles").select("*");
        const users = data.users.map((u) => {
          const p = profs?.find((x) => x.id === u.id);
          return { id: u.id, email: u.email, full_name: p?.full_name ?? "", role: p?.role ?? "user", share_admin: !!p?.share_admin, share_all: !!p?.share_all, cat_edit: !!p?.cat_edit, family_id: p?.family_id ?? null, created_at: u.created_at, last_sign_in_at: u.last_sign_in_at };
        }).sort((a, b) => (a.created_at < b.created_at ? -1 : 1));
        return json({ users });
      }
      case "create": {
        const email = String(b.email || "").trim().toLowerCase();
        if (!okMail(email)) return json({ error: "Zadej platný e-mail." }, 400);
        if (!okPw(b.password)) return json({ error: PW_MSG }, 400);
        const role = b.role === "admin" ? "admin" : "user";
        const { data, error } = await admin.auth.admin.createUser({
          email, password: b.password, email_confirm: true,
          user_metadata: { full_name: String(b.full_name || "").trim() },
        });
        if (error) {
          if (/already|registered|exists/i.test(error.message)) return json({ error: "Účet s tímto e-mailem už existuje." }, 400);
          throw error;
        }
        const pr: Record<string, unknown> = { role };
        if (b.family_id) pr.family_id = String(b.family_id);
        const { error: pe } = await admin.from("profiles").update(pr).eq("id", data.user.id);
        if (pe) return json({ error: "Účet je založený, ale nepodařilo se nastavit roli nebo rodinu. Doplň je přes Upravit." }, 500);
        return json({ ok: true, id: data.user.id });
      }
      case "update": {
        const id = String(b.id || "");
        if (!id) return json({ error: "Chybí účet." }, 400);
        const au: Record<string, unknown> = {};
        const pr: Record<string, unknown> = {};
        if (b.email !== undefined) {
          const email = String(b.email || "").trim().toLowerCase();
          if (!okMail(email)) return json({ error: "Zadej platný e-mail." }, 400);
          au.email = email; au.email_confirm = true; pr.email = email;
        }
        if (b.password) {
          if (!okPw(b.password)) return json({ error: PW_MSG }, 400);
          au.password = b.password;
        }
        if (b.full_name !== undefined) { pr.full_name = String(b.full_name || "").trim(); au.user_metadata = { full_name: pr.full_name }; }
        if (b.role !== undefined) {
          const role = b.role === "admin" ? "admin" : "user";
          if (id === me && role !== "admin") return json({ error: "Sobě roli správce odebrat nemůžeš." }, 400);
          pr.role = role;
        }
        if (b.share_admin !== undefined) pr.share_admin = !!b.share_admin;
        if (b.share_all !== undefined) pr.share_all = !!b.share_all;
        if (b.cat_edit !== undefined) pr.cat_edit = !!b.cat_edit;
        if (b.family_id !== undefined) pr.family_id = b.family_id ? String(b.family_id) : null;
        if (Object.keys(au).length) {
          const { error } = await admin.auth.admin.updateUserById(id, au);
          if (error) {
            if (/already|registered|exists/i.test(error.message)) return json({ error: "Jiný účet už tento e-mail používá." }, 400);
            throw error;
          }
        }
        if (Object.keys(pr).length) {
          const { error } = await admin.from("profiles").update(pr).eq("id", id);
          if (error) throw error;
        }
        return json({ ok: true });
      }
      case "set_password": {
        if (!okPw(b.password)) return json({ error: PW_MSG }, 400);
        const { error } = await admin.auth.admin.updateUserById(String(b.id), { password: b.password });
        if (error) throw error;
        return json({ ok: true });
      }
      case "delete": {
        if (b.id === me) return json({ error: "Vlastní účet smazat nelze." }, 400);
        const { error } = await admin.auth.admin.deleteUser(String(b.id));
        if (error) throw error;
        return json({ ok: true });
      }
      default:
        return json({ error: "Neznámá akce." }, 400);
    }
  } catch (e) {
    return json({ error: (e as Error).message || "Chyba serveru." }, 500);
  }
});
