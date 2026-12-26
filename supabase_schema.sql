-- =========================================================================
-- RedLibre v4 · Esquema SQL Multi-Institución (Supabase / PostgreSQL)
-- Garantiza aislamiento estricto (RLS): cada organismo gestiona solo su personal.
-- Compatible tanto para instalación nueva como para actualizar v3 sin perder datos.
-- =========================================================================

create table if not exists public.institutions (
  id text primary key, -- 'pc', 'bomberos', 'seguridad'
  name text not null,
  short_name text not null default '',
  color_hex text not null default '#0d9488',
  created_at timestamptz default now()
);

insert into public.institutions (id, name, short_name, color_hex) values
  ('pc', 'Protección Civil', 'PC', '#d97706'),
  ('bomberos', 'Cuerpo de Bomberos', 'Bomberos', '#dc2626'),
  ('seguridad', 'Seguridad Ciudadana', 'Seguridad', '#2563eb')
on conflict (id) do update set
  name = excluded.name,
  short_name = excluded.short_name,
  color_hex = excluded.color_hex;

-- Perfiles de administradores del panel (vinculados a auth.users de Supabase)
create table if not exists public.panel_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  org_id text not null references public.institutions(id),
  full_name text not null,
  role text not null default 'operador', -- 'admin', 'operador'
  created_at timestamptz default now()
);

alter table public.panel_admins add column if not exists role text not null default 'operador';

-- Personal oficial acreditado por cada institución (solo su propio org_id)
create table if not exists public.official_personnel (
  id uuid primary key default gen_random_uuid(),
  org_id text not null references public.institutions(id),
  device_id text not null, -- ID fijo RL-XXXX del teléfono del funcionario
  full_name text not null,
  rank_unit text not null default '',
  active boolean not null default true,
  accredited_by uuid references auth.users(id),
  created_at timestamptz default now(),
  unique (device_id)
);

-- Alertas SOS recibidas desde la app Android RedLibre (puente HTTPS /api/bridge)
create table if not exists public.sos_alerts (
  id text primary key,
  sender_id text not null,
  sender_name text not null,
  category text not null default 'SOS',
  priority text not null default 'alta', -- 'alta', 'media', 'baja'
  text text not null,
  lat double precision,
  lon double precision,
  hops integer not null default 0,
  is_drill boolean not null default false,
  status text not null default 'ACTIVE', -- ACTIVE, EN_ROUTE, ATTENDED, FALSE_ALARM
  response_notes text,
  handled_by_org text references public.institutions(id),
  handled_by_name text,
  responded_at timestamptz,
  resolved_at timestamptz,
  relayed_by_id text,
  source text,
  received_at timestamptz not null default now()
);

-- Actualizaciones seguras si la tabla ya existía en v3
alter table public.sos_alerts add column if not exists priority text not null default 'alta';
alter table public.sos_alerts add column if not exists response_notes text;
alter table public.sos_alerts add column if not exists responded_at timestamptz;
alter table public.sos_alerts add column if not exists resolved_at timestamptz;

-- Lista de IDs bloqueados por falsas alarmas o abuso
create table if not exists public.blocked_ids (
  device_id text primary key,
  reason text not null,
  blocked_by_org text not null references public.institutions(id),
  blocked_by_name text not null,
  created_at timestamptz default now()
);

-- Registro de auditoría inmutable
create table if not exists public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  org_id text not null references public.institutions(id),
  actor_name text not null,
  action text not null,
  target text not null,
  created_at timestamptz default now()
);

-- Índices para respuesta rápida
create index if not exists idx_sos_alerts_received on public.sos_alerts(received_at desc);
create index if not exists idx_sos_alerts_status on public.sos_alerts(status);
create index if not exists idx_official_personnel_org on public.official_personnel(org_id);
create index if not exists idx_audit_logs_org_time on public.audit_logs(org_id, created_at desc);

-- Activar Row Level Security (RLS)
alter table public.panel_admins enable row level security;
alter table public.official_personnel enable row level security;
alter table public.sos_alerts enable row level security;
alter table public.blocked_ids enable row level security;
alter table public.audit_logs enable row level security;

-- Función auxiliar: obtiene la institución del administrador autenticado
create or replace function public.current_admin_org()
returns text language sql stable security definer as $$
  select org_id from public.panel_admins where user_id = auth.uid() limit 1;
$$;

-- CORRECCIÓN CLAVE v4: permitir al administrador leer SU propia fila en panel_admins
drop policy if exists "panel_admins_select_self" on public.panel_admins;
create policy "panel_admins_select_self"
  on public.panel_admins for select
  using (user_id = auth.uid());

-- Aislamiento estricto: cada institución SOLO puede leer/insertar/editar SU propio personal
drop policy if exists "personnel_select_own_org" on public.official_personnel;
create policy "personnel_select_own_org"
  on public.official_personnel for select
  using (org_id = public.current_admin_org());

drop policy if exists "personnel_insert_own_org" on public.official_personnel;
create policy "personnel_insert_own_org"
  on public.official_personnel for insert
  with check (org_id = public.current_admin_org());

drop policy if exists "personnel_update_own_org" on public.official_personnel;
create policy "personnel_update_own_org"
  on public.official_personnel for update
  using (org_id = public.current_admin_org())
  with check (org_id = public.current_admin_org());

-- Alertas SOS: visibles y actualizables por cualquier administrador autenticado
drop policy if exists "alerts_select_admins" on public.sos_alerts;
create policy "alerts_select_admins"
  on public.sos_alerts for select
  using (public.current_admin_org() is not null);

drop policy if exists "alerts_insert_admins" on public.sos_alerts;
create policy "alerts_insert_admins"
  on public.sos_alerts for insert
  with check (public.current_admin_org() is not null);

drop policy if exists "alerts_update_admins" on public.sos_alerts;
create policy "alerts_update_admins"
  on public.sos_alerts for update
  using (public.current_admin_org() is not null);

-- Bloqueos y auditoría
drop policy if exists "blocked_select_admins" on public.blocked_ids;
create policy "blocked_select_admins"
  on public.blocked_ids for select
  using (public.current_admin_org() is not null);

drop policy if exists "blocked_insert_own_org" on public.blocked_ids;
create policy "blocked_insert_own_org"
  on public.blocked_ids for insert
  with check (blocked_by_org = public.current_admin_org());

drop policy if exists "blocked_delete_own_org" on public.blocked_ids;
create policy "blocked_delete_own_org"
  on public.blocked_ids for delete
  using (blocked_by_org = public.current_admin_org());

drop policy if exists "audit_select_own_org" on public.audit_logs;
create policy "audit_select_own_org"
  on public.audit_logs for select
  using (org_id = public.current_admin_org());

drop policy if exists "audit_insert_own_org" on public.audit_logs;
create policy "audit_insert_own_org"
  on public.audit_logs for insert
  with check (org_id = public.current_admin_org());

-- =========================================================================
-- PASO PARA ASIGNAR TU CORREO REAL COMO BOMBEROS (Y PROBAR EN VIVO):
-- 1. Ve a Supabase -> Authentication -> Users -> Add user -> Create new user
--    (pon TU correo real y una contraseña; marca "Auto Confirm User").
-- 2. Luego corre este INSERT cambiando TU_CORREO@ejemplo.com:
--
-- insert into public.panel_admins (user_id, org_id, full_name, role)
-- select id, 'bomberos', 'Operador Bomberos', 'admin'
-- from auth.users
-- where email = 'TU_CORREO@ejemplo.com'
-- on conflict (user_id) do update set
--   org_id = excluded.org_id,
--   full_name = excluded.full_name,
--   role = excluded.role;
--
-- Para cambiarlo después por el correo oficial real de Bomberos, repite el
-- paso 1 con el correo oficial y actualiza el `where email = ...` (y borra
-- tu usuario de prueba en Authentication -> Users).
-- =========================================================================
