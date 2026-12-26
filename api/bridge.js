// Endpoint Serverless para Vercel (/api/bridge) - RedLibre v4
// Recibe paquetes JSON POST desde la app Android RedLibre v1.8+ / v1.9+
// GET /api/bridge devuelve el estado en vivo para verificación rápida en navegador.

function inferPriority(text, category) {
  const t = `${category || ""} ${text || ""}`.toLowerCase();
  if (/incendio|fuego|humo|explosi|herido|sangr|accidente|choque|robo|arma|derrumbe|inundaci|atrapado|infarto|emergencia|sos|auxilio/.test(t)) {
    return "alta";
  }
  if (/sin luz|apag|agua|poste|arbol|árbol|cable|obstru|ayuda/.test(t)) {
    return "media";
  }
  return "baja";
}

function inferCategory(pkt) {
  if (pkt.category && String(pkt.category).trim()) return String(pkt.category).trim();
  const t = String(pkt.text || "").toLowerCase();
  if (/incendio|fuego|humo|gas|explosi/.test(t)) return "Incendio / Gas";
  if (/herido|sangr|ambulancia|infarto|desmay|m[eé]dic/.test(t)) return "Médica";
  if (/derrumbe|inundaci|desliz|lluvia|quebrada|crecida|sismo|terremoto/.test(t)) return "Riesgo Natural";
  if (/robo|asalto|arma|violencia|sospechoso|pelea|secuestro/.test(t)) return "Seguridad";
  if (/accidente|choque|atropello|veh[ií]culo|tr[aá]nsito/.test(t)) return "Accidente Vial";
  return pkt.type === "SOS" ? "SOS General" : "Reporte";
}

export default async function handler(req, res) {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type");

  if (req.method === "OPTIONS") {
    return res.status(200).end();
  }

  if (req.method === "GET") {
    const configured = Boolean(process.env.SUPABASE_URL && process.env.SUPABASE_SERVICE_ROLE_KEY);
    return res.status(200).json({
      ok: true,
      service: "RedLibre Bridge v4",
      status: configured ? "online" : "missing_env_vars",
      timestamp: new Date().toISOString(),
    });
  }

  if (req.method !== "POST") {
    return res.status(405).json({ error: "Solo se permite GET o POST" });
  }

  const supabaseUrl = process.env.SUPABASE_URL;
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!supabaseUrl || !serviceKey) {
    return res.status(500).json({ error: "Faltan variables SUPABASE_URL o SUPABASE_SERVICE_ROLE_KEY en Vercel" });
  }

  const pkt = typeof req.body === "string" ? JSON.parse(req.body || "{}") : (req.body || {});
  if (!pkt.id || !pkt.text) {
    return res.status(400).json({ error: "Paquete incompleto (requiere id y text)" });
  }

  const senderId = String(pkt.senderId || "SIN-ID").trim().toUpperCase();

  // Verificar si el ID emisor está bloqueado por falsas alarmas
  try {
    const blkRes = await fetch(
      `${supabaseUrl}/rest/v1/blocked_ids?device_id=eq.${encodeURIComponent(senderId)}&select=device_id`,
      { headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` } }
    );
    if (blkRes.ok) {
      const blocked = await blkRes.json();
      if (Array.isArray(blocked) && blocked.length > 0) {
        return res.status(200).json({ ok: true, ignored: "blocked_id" });
      }
    }
  } catch (_) {
    // Continuar si el chequeo transitorio falla para no perder una emergencia real
  }

  // Las actualizaciones de estado se gestionan solo desde el panel autenticado
  if (pkt.type === "ALERT_STATUS") {
    return res.status(200).json({ ok: true, ignored: "status_managed_in_panel" });
  }

  const category = inferCategory(pkt);
  const priority = pkt.priority || inferPriority(pkt.text, category);

  const row = {
    id: String(pkt.id),
    sender_id: senderId,
    sender_name: String(pkt.sender || "Ciudadano").slice(0, 80),
    category,
    priority,
    text: String(pkt.text).slice(0, 1000),
    lat: typeof pkt.lat === "number" && Number.isFinite(pkt.lat) ? pkt.lat : null,
    lon: typeof pkt.lon === "number" && Number.isFinite(pkt.lon) ? pkt.lon : null,
    hops: Number(pkt.hops || 0),
    is_drill: Boolean(pkt.isDrill),
    status: "ACTIVE",
    relayed_by_id: pkt.relayedById ? String(pkt.relayedById) : null,
    source: pkt.source ? String(pkt.source) : "RedLibre-Android",
  };

  const insertRes = await fetch(`${supabaseUrl}/rest/v1/sos_alerts`, {
    method: "POST",
    headers: {
      apikey: serviceKey,
      Authorization: `Bearer ${serviceKey}`,
      "Content-Type": "application/json",
      Prefer: "resolution=ignore-duplicates",
    },
    body: JSON.stringify(row),
  });

  if (!insertRes.ok) {
    const errText = await insertRes.text();
    return res.status(502).json({ error: "Error guardando en Supabase", detail: errText });
  }

  return res.status(200).json({ ok: true, id: row.id, category, priority });
}
