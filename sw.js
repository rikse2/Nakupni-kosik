// Nákupní košík – offline: aplikace se načte i bez signálu (data řeší index.html)
// jméno cache podle verze aplikace (sw.js?v=VER): po aktualizaci se stará cache smaže
const C='kosik-'+(new URL(self.location.href).searchParams.get('v')||'v1');
self.addEventListener('install',e=>{self.skipWaiting();e.waitUntil(caches.open(C).then(c=>Promise.all(['./','./manifest.json','./icon-192.png','./apple-touch-icon.png','./vendor/supabase-2.45.4.js','./data.js','./config.js','./vendor/pisma/quicksand-latin.woff2','./vendor/pisma/quicksand-latin-ext.woff2'].map(u=>c.add(u).catch(()=>{})))))});
self.addEventListener('activate',e=>e.waitUntil((async()=>{for(const k of await caches.keys())if(k!=C)await caches.delete(k);await self.clients.claim()})()));
self.addEventListener('fetch',e=>{const r=e.request;if(r.method!='GET')return;const u=new URL(r.url);
 if(u.hostname.endsWith('supabase.co'))return;
 if(/^\/(rest|auth|realtime|functions|storage|graphql)\/v1\//.test(u.pathname))return; // databáze na stejné adrese (Synology): nikdy z cache
 if(u.origin==location.origin){ // síť napřed, bez signálu uložená verze
  const nav=r.mode=='navigate',doc=nav||u.pathname.endsWith('/')||u.pathname.endsWith('.html');
  const old=async()=>{const c=await caches.open(C);return (await c.match(new Request(u.origin+u.pathname)))||(await c.match(r,{ignoreSearch:true}))||(nav?await c.match('./'):undefined)};
  const net=(async()=>{const n=await fetch(r);if(n.ok){const c=await caches.open(C);await c.put(doc?new Request(u.origin+u.pathname):r,n.clone()).catch(()=>{})}return n})();
  e.waitUntil(net.catch(()=>{}));
  e.respondWith((async()=>{try{
    // slabý signál: když stránka do 4 s nepřijde, otevře se uložená (nová se zatím stáhne na příště)
    const n=nav?await Promise.race([net,new Promise(z=>setTimeout(z,4000)).then(async()=>await old()||net)]):await net;
    return n.status>=500?(await old())||n:n; // server neběží (chybová stránka Cloudflare): uložená verze
  }catch(x){return (await old())||Response.error()}})())}
});
// 🔔 připomínka nedokončeného nákupu
self.addEventListener('push',e=>{let d={};try{d=e.data.json()}catch(x){d={title:'🛒 Nákupní košík',body:e.data?e.data.text():''}}
 e.waitUntil(self.registration.showNotification(d.title||'🛒 Nákupní košík',{body:d.body||'',tag:d.tag||'kosik',icon:'./icon-192.png',badge:'./icon-192.png',data:{url:d.url||'./'}}))});
self.addEventListener('notificationclick',e=>{e.notification.close();let url=new URL((e.notification.data&&e.notification.data.url)||'./',self.registration.scope).href;if(!url.startsWith(self.registration.scope))url=self.registration.scope;const l=new URL(url).searchParams.get('l');
 e.waitUntil((async()=>{const cs=await self.clients.matchAll({type:'window',includeUncontrolled:true});for(const c of cs){if(c.url.startsWith(self.registration.scope)){await c.focus();if(l)c.postMessage({kosikList:l});return}}await self.clients.openWindow(url)})())});
