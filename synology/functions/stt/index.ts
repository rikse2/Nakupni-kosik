// Nákupní košík – přepis diktování (zvuk → text) přes Whisper (Groq nebo OpenAI); jen pro přihlášené uživatele
const CORS={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization, x-client-info, apikey, content-type','Access-Control-Allow-Methods':'POST, OPTIONS'};
const J=(o:unknown,s=200)=>new Response(JSON.stringify(o),{status:s,headers:{...CORS,'Content-Type':'application/json'}});
Deno.serve(async(req)=>{
 if(req.method==='OPTIONS')return new Response('ok',{headers:CORS});
 if(req.method!=='POST')return J({error:'method'},405);
 const tok=(req.headers.get('authorization')||'').replace(/^Bearer\s+/i,'');
 if(!tok)return J({error:'auth'},401);
 try{const u=await fetch(Deno.env.get('SUPABASE_URL')+'/auth/v1/user',{headers:{Authorization:'Bearer '+tok,apikey:Deno.env.get('SUPABASE_ANON_KEY')||''}});const j=u.ok?await u.json():null;if(!j||!j.id)return J({error:'auth'},401)}catch{return J({error:'auth'},401)}
 const groq=Deno.env.get('GROQ_API_KEY'),oa=Deno.env.get('OPENAI_API_KEY');
 if(!groq&&!oa)return J({error:'nokey'},503);
 const ct=req.headers.get('content-type')||'audio/mp4';
 const buf=await req.arrayBuffer();
 if(!buf.byteLength)return J({error:'empty'},400);
 if(buf.byteLength>8*1024*1024)return J({error:'big'},413);
 const ext=/webm/.test(ct)?'webm':/ogg/.test(ct)?'ogg':/wav/.test(ct)?'wav':/mpeg|mp3/.test(ct)?'mp3':'m4a';
 const fd=new FormData();
 fd.append('file',new Blob([buf],{type:ct.split(';')[0]}),'diktat.'+ext);
 fd.append('model',groq?'whisper-large-v3':'gpt-4o-mini-transcribe');
 fd.append('language','cs');
 fd.append('response_format','json');
 fd.append('prompt','Nákupní seznam: mléko, dva rohlíky, banány, máslo, pivo, toaletní papír.');
 const url=groq?'https://api.groq.com/openai/v1/audio/transcriptions':'https://api.openai.com/v1/audio/transcriptions';
 try{
  const r=await fetch(url,{method:'POST',headers:{Authorization:'Bearer '+(groq||oa)},body:fd});
  const t=await r.text();
  if(!r.ok)return J({error:'upstream',status:r.status},502);
  let o:any={};try{o=JSON.parse(t)}catch{o={text:t}}
  return J({text:String(o.text||'').trim()});
 }catch(e){return J({error:'fetch'},502)}
});
