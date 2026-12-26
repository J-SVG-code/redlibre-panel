// Configuración pública de RedLibre Panel Web v4
// La llave publishable es segura para navegador cuando RLS está activo en Supabase.
// La secret key NUNCA va aquí: solo en Vercel -> Settings -> Environment Variables (SUPABASE_SERVICE_ROLE_KEY).
window.REDLIBRE_CONFIG = {
  SUPABASE_URL: "https://nonivgtlqmtlwrgkmsvi.supabase.co",
  SUPABASE_ANON_KEY: "sb_publishable_1U7VDb3bY18Al9UQ8LqLLQ_e8bFePBH",
  BRIDGE_URL: "https://redlibre-panel-j-svg-code.vercel.app/api/bridge",
  POLL_INTERVAL_MS: 6000,
  VERSION: "4.0.0"
};
