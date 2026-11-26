(function(){
  const cfg=window.GR_SUPABASE_CONFIG;
  if(!cfg||!cfg.url||!cfg.anonKey||cfg.url.includes('SEU-PROJETO')||cfg.anonKey.includes('SUA_CHAVE')){
    console.warn('Supabase ainda não configurado. Preencha supabase-config.js.');
    window.grSupabase=null;
    return;
  }
  if(!window.supabase?.createClient){
    console.error('Biblioteca Supabase não foi carregada.');
    window.grSupabase=null;
    return;
  }
  window.grSupabase=window.supabase.createClient(cfg.url,cfg.anonKey,{
    auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}
  });
})();
