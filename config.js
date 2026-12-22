// Nákupní košík – kam se aplikace připojuje.
// Tento soubor platí jen pro starou adresu na GitHub Pages. Na Synology je v docker/kosik/aplikace
// vlastní config.js (adresa NASu), který aktualizace-webu.sh nepřepisuje – proto tu nehrozí zacyklení.
window.KOSIK_SB={url:'https://oqrjunyxrewpksvpfzgs.supabase.co',key:'sb_publishable_eL4aQqE_M9Ug_7Yn3r8DRQ_mQ7PcSSG'};
// Od 22. 12. 2026 běží košík na https://kosik.rikse.cz – stará adresa tam přesměruje (i s ?l= z oznámení).
(function(){
  if(!/github\.io$/.test(location.hostname))return;
  var to='https://kosik.rikse.cz/'+location.search+location.hash,done=false;
  function go(){if(done)return;done=true;location.replace(to)}
  try{document.documentElement.style.visibility='hidden'}catch(e){}
  try{
    if('serviceWorker' in navigator){
      navigator.serviceWorker.getRegistrations().then(function(rs){return Promise.all(rs.map(function(r){return r.unregister()}))}).then(go,go);
      setTimeout(go,800);
    }else go();
  }catch(e){go()}
})();
