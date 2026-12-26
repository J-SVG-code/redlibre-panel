# RedLibre · Panel Web Institucional v4

Panel unificado y listo para producción real (**un solo envase**) para **Protección Civil**, **Cuerpo de Bomberos** y **Seguridad Ciudadana**.

## Novedades v4
- **Login real con Supabase Auth**: sin botones ni claves de demostración falsas. El panel detecta automáticamente el organismo (`pc`, `bomberos`, `seguridad`) según la tabla `public.panel_admins`.
- **Corrección RLS crítica**: se añadió la política `panel_admins_select_self` para que cada operador pueda leer su propia institución al iniciar sesión.
- **Tema Claro / Oscuro**: inicia en modo claro de alto contraste (cómodo de día) con botón **Oscuro** para guardias nocturnas.
- **Tiempo real**: actualización automática cada 6 segundos, banner visual y alerta sonora opcional (Web Audio).
- **Flujo completo de respuesta**: `ACTIVA` → `EN CAMINO` → `ATENDIDA` / `FALSA ALARMA`, con notas del operador, cálculo de tiempo promedio de respuesta, sugerencia automática de institución y botón **Abrir mapa**.
- **Endpoint `/api/bridge` mejorado**: incluye verificación `GET` en vivo (`https://redlibre-panel-j-svg-code.vercel.app/api/bridge`) y clasificación automática de categoría y prioridad.

## Pasos para dejar tu prueba REAL como Bomberos funcionando ya
1. En **Supabase → SQL Editor**, pega y ejecuta el archivo **`supabase_schema.sql`**.
2. En **Supabase → Authentication → Users**, toca **Add user → Create new user**, escribe **tu correo real** y una contraseña, y marca **Auto Confirm User**.
3. Vuelve a **SQL Editor** y ejecuta (cambiando `TU_CORREO@ejemplo.com`):

```sql
insert into public.panel_admins (user_id, org_id, full_name, role)
select id, 'bomberos', 'Operador Bomberos', 'admin'
from auth.users
where email = 'TU_CORREO@ejemplo.com'
on conflict (user_id) do update set
  org_id = excluded.org_id,
  full_name = excluded.full_name,
  role = excluded.role;
```

4. Sube los archivos sueltos de este ZIP a tu repositorio **`redlibre-panel`** en GitHub (reemplazando los anteriores). Vercel se actualiza automáticamente en ~20 segundos.
5. Entra a `https://redlibre-panel-j-svg-code.vercel.app`, inicia sesión con tu correo y contraseña, y usa la pestaña **Conexión y Pruebas** para probar el puente `/api/bridge` y enviar un simulacro real a la base de datos.

*(Cuando entregues el sistema al Cuerpo de Bomberos real, solo creas el correo oficial en Authentication → Users, corres el mismo INSERT con ese correo y borras tu correo de prueba).*
