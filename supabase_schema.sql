-- Esquema SQL multi-institución con aislamiento estricto (Row Level Security) para Supabase / PostgreSQL.
-- Garantiza que Protección Civil, Bomberos y Seguridad Ciudadana SOLO puedan gestionar su propio personal.

create table if not exists public.institutions (
  id text primary key, -- 'pc', 'bomberos', 'seguridad'
  name text not null,
  created_at timestamptz default now()
);

insert into public.institutions (id, name) values
  ('pc', 'Protección Civil'),
  ('bomberos', 'Cuerpo de Bomberos'),
  ('seguridad', 'Secretaría de Seguridad Ciudadana')
on conflict (id) do nothing;

-- Perfiles de administradores del panel (vinculados a auth.users de Supabase)
create table if not exists public.panel_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  org_id text not null references public.institutions(id),
  full_name text not null,
  created_at timestamptz default now()
);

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

-- Alertas SOS recibidas desde la app Android RedLibre-v1.8.0 (puente HTTPS)
create table if not exists public.sos_alerts (
  id text primary key,
  sender_id text not null,
  sender_name text not null,
  category text not null default 'Ayuda urgente',
  text text not null,
  lat double precision,
  lon double precision,
  hops integer not null default 0,
  is_drill boolean not null default false,
  status text not null default 'ACTIVE', -- ACTIVE, ATTENDED, FALSE_ALARM
  handled_by_org text references public.institutions(id),
  handled_by_name text,
  relayed_by_id text,
  source text,
  received_at timestamptz not null default now()
);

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

-- Aislamiento estricto: cada institución SOLO puede leer/insertar/editar SU propio personal
create policy "personnel_select_own_org"
  on public.official_personnel for select
  using (org_id = public.current_admin_org());

create policy "personnel_insert_own_org"
  on public.official_personnel for insert
  with check (org_id = public.current_admin_org());

create policy "personnel_update_own_org"
  on public.official_personnel for update
  using (org_id = public.current_admin_org())
  with check (org_id = public.current_admin_org());

-- Alertas SOS: visibles y gestionables por cualquier administrador institucional autenticado
create policy "alerts_select_admins"
  on public.sos_alerts for select
  using (public.current_admin_org() is not null);

create policy "alerts_update_admins"
  on public.sos_alerts for update
  using (public.current_admin_org() is not null);

-- Bloqueos y auditoría: visibles para todos los admins; inserción solo con su propio org_id
create policy "blocked_select_admins"
  on public.blocked_ids for select
  using (public.current_admin_org() is not null);

create policy "blocked_insert_own_org"
  on public.blocked_ids for insert
  with check (blocked_by_org = public.current_admin_org());

create policy "audit_select_own_org"
  on public.audit_logs for select
  using (org_id = public.current_admin_org());

create policy "audit_insert_own_org"
  on public.audit_logs for insert
  with check (org_id = public.current_admin_org());
