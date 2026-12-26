// Configuración de Supabase (proyecto redlibre-la-guaira).
// La llave publishable es segura para navegador cuando RLS está activo.
// La secret key NUNCA va aquí: solo en las variables de entorno de Vercel (SUPABASE_SERVICE_ROLE_KEY).
window.REDLIBRE_CONFIG = {
  SUPABASE_URL: "https://nonivgtlqmtlwrgkmsvi.supabase.co",
  SUPABASE_ANON_KEY: "sb_publishable_1U7VDb3bY18Al9UQ8LqLLQ_e8bFePBH",
  // Correos de demostración (solo respaldo local mientras no se conecte login de Supabase Auth)
  DEMO_ACCOUNTS: {
    pc: { email: "pc@redlibre.demo", pass: "pc2026", name: "Protección Civil" },
    bomberos: { email: "bomberos@redlibre.demo", pass: "bomberos2026", name: "Cuerpo de Bomberos" },
    seguridad: { email: "seguridad@redlibre.demo", pass: "seguridad2026", name: "Seguridad Ciudadana" }
  }
};
