// Endpoint Serverless para Vercel (/api/bridge)
// Recibe directamente el JSON POST que envía la app Android RedLibre-v1.8.0 (MeshService.postPacketToBridge)
// Variables de entorno requeridas en Vercel:
//   SUPABASE_URL
//   SUPABASE_SERVICE_ROLE_KEY

export default async function handler(req, res) {
  if (req.method === "OPTIONS") {
    res.setHeader("Access-Control-Allow-Origin", "*");
    res.setHeader("Access-Control-Allow-Methods", "POST, OPTIONS");
    res.setHeader("Access-Control-Allow-Headers", "Content-Type");
    return res.status(200).end();
  }

  if (req.method !== "POST") {
    return res.status(405).json({ error: "Solo se permite POST" });
  }

  const supabaseUrl = process.env.SUPABASE_URL;
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!supabaseUrl || !serviceKey) {
    return res.status(500).json({ error: "Faltan variables SUPABASE_URL o SUPABASE_SERVICE_ROLE_KEY" });
  }

  const pkt = req.body || {};
  if (!pkt.id || !pkt.text) {
    return res.status(400).json({ error: "Paquete incompleto" });
  }

  // Verificar si el ID emisor está bloqueado por falsas alarmas
  const senderId = String(pkt.senderId || "SIN-ID");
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

  // Si es una actualización de estado (ALERT_STATUS), ignorar en puente público para que solo los entes resuelvan
  if (pkt.type === "ALERT_STATUS") {
    return res.status(200).json({ ok: true, ignored: "status_managed_in_panel" });
  }

  // Guardar alerta SOS o mensaje relevante en Supabase
  const row = {
    id: String(pkt.id),
    sender_id: senderId,
    sender_name: String(pkt.sender || "Ciudadano"),
    category: pkt.type === "SOS" ? "SOS" : "Mensaje",
    text: String(pkt.text),
    lat: typeof pkt.lat === "number" ? pkt.lat : null,
    lon: typeof pkt.lon === "number" ? pkt.lon : null,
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
    return res.status(502).json({ error: "Error guardando en base de datos", detail: errText });
  }

  return res.status(200).json({ ok: true, id: row.id });
}
