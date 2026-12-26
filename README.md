# RedLibre · Panel Institucional Web (PWA)

Panel web aislado para **Protección Civil**, **Cuerpo de Bomberos** y **Secretaría de Seguridad Ciudadana**. Funciona en **computadora, tablet y teléfono** y se puede instalar en la pantalla de inicio como PWA.

## Qué incluye este paquete
- `index.html`: Panel completo con login independiente por institución, despacho de alertas SOS, gestión de personal oficial aislado por organismo (`org_id`), bloqueo de IDs por falsas alarmas y registro de auditoría. Funciona de inmediato en **modo prueba local** para demostraciones.
- `manifest.json` y `sw.js`: Soporte PWA para uso móvil y de escritorio.
- `supabase_schema.sql`: Esquema PostgreSQL con **Row Level Security (RLS)** estricto: ningún administrador puede ver, acreditar ni modificar personal de otra institución.
- `api/bridge.js`: Endpoint HTTPS listo para desplegar en **Vercel** que recibe automáticamente el JSON que envía la app Android **RedLibre v1.8.0**.

## Cuentas de prueba local (solo demostración en `index.html`)
- **Protección Civil:** usuario `pc` · clave `pc2026`
- **Cuerpo de Bomberos:** usuario `bomberos` · clave `bomberos2026`
- **Seguridad Ciudadana:** usuario `seguridad` · clave `seguridad2026`

*(En producción real, estas cuentas se reemplazan por Supabase Auth con claves seguras asignadas a cada institución.)*

## Cómo ponerlo en línea gratis (Vercel + Supabase)
1. Crea un proyecto en **Supabase** y ejecuta el contenido de `supabase_schema.sql` en el *SQL Editor*.
2. Crea 3 usuarios en *Authentication → Users* (uno por cada institución) y agrégalos a la tabla `panel_admins` con su `org_id` (`'pc'`, `'bomberos'` o `'seguridad'`).
3. Sube esta carpeta a un repositorio en **GitHub** e impórtalo en **Vercel**.
4. En Vercel agrega las variables de entorno `SUPABASE_URL` y `SUPABASE_SERVICE_ROLE_KEY`.
5. Tu **URL de puente** será `https://TU-DOMINIO.vercel.app/api/bridge` — esa es la URL que se pega en *Ajustes → URL puente internet* dentro de **RedLibre Android**.
