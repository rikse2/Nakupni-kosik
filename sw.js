// Nákupní košík – offline: aplikace se načte i bez signálu (data řeší index.html)
// jméno cache podle verze aplikace (sw.js?v=VER): po aktualizaci se stará cache smaže
const C='kosik-'+(new URL(self.location.href).searchParams.get('v')||'v1');
self.addEventListener('install',e=>{self.skipWaiting();e.waitUntil(caches.open(C).then(c=>Promise.all(['./','./manifest.json','./icon-192.png','./apple-touch-icon.png','./vendor/supabase-2.45.4.js','./data.js','./config.js','https://fonts.googleapis.com/css2?family=Manrope:wght@400;500;600;700;800&display=swap'].map(u=>c.add(u).catch(()=>{})))))});
self.addEventListener('activate',e=>e.waitUntil((async()=>{for(const k of await caches.keys())if(k!=C)await caches.delete(k);await self.clients.claim()})()));
self.addEventListener('fetch',e=>{const r=e.request;if(r.method!='GET')return;const u=new URL(r.url);
 if(u.hostname.endsWith('supabase.co'))return;
 if(/^\/(rest|auth|realtime|functions|storage|graphql)\/v1\//.test(u.pathname))return; // databáze na stejné adrese (Synology): nikdy z cache
 if(u.origin==location.origin){ // síť napřed, bez signálu uložená verze
  e.respondWith((async()=>{try{const n=await fetch(r);if(n.ok&&(r.mode=='navigate'||u.pathname.endsWith('/')||u.pathname.endsWith('.html'))){const c=await caches.open(C);c.put(new Request(u.origin+u.pathname),n.clone())}else if(n.ok){const c=await caches.open(C);c.put(r,n.clone())}return n}catch(x){const c=await caches.open(C);return (await c.match(new Request(u.origin+u.pathname)))||(await c.match(r,{ignoreSearch:true}))||(await c.match('./'))||Response.error()}})());return}
 if(/cdn\.jsdelivr\.net|fonts\.googleapis\.com|fonts\.gstatic\.com/.test(u.hostname)){ // knihovny a písmo: z cache, na pozadí obnovit
  e.respondWith((async()=>{const c=await caches.open(C),m=await c.match(r);const f=fetch(r).then(n=>{if(n.ok||n.type=='opaque')c.put(r,n.clone());return n}).catch(()=>m);return m||f})())}
});
// 🔔 připomínka nedokončeného nákupu
self.addEventListener('push',e=>{let d={};try{d=e.data.json()}catch(x){d={title:'🛒 Nákupní košík',body:e.data?e.data.text():''}}
 e.waitUntil(self.registration.showNotification(d.title||'🛒 Nákupní košík',{body:d.body||'',tag:d.tag||'kosik',icon:'./icon-192.png',badge:'./icon-192.png',data:{url:d.url||'./'}}))});
self.addEventListener('notificationclick',e=>{e.notification.close();const url=new URL((e.notification.data&&e.notification.data.url)||'./',self.registration.scope).href,l=new URL(url).searchParams.get('l');
 e.waitUntil((async()=>{const cs=await self.clients.matchAll({type:'window',includeUncontrolled:true});for(const c of cs){if(c.url.startsWith(self.registration.scope)){await c.focus();if(l)c.postMessage({kosikList:l});return}}await self.clients.openWindow(url)})())});
