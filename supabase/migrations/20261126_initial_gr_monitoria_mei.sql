-- GR Monitoria MEI | Banco de dados inicial (Supabase/PostgreSQL)
-- Modelo de persistência compatível com o estado atual do aplicativo.
-- Cada conta autenticada possui somente o seu próprio estado; RLS impede acesso de terceiros.
-- Execute uma única vez no SQL Editor do projeto Supabase.

create table if not exists public.app_state (
  owner_id uuid primary key references auth.users(id) on delete cascade,
  state jsonb not null default '{"settings":{},"clients":[]}'::jsonb,
  schema_version integer not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint app_state_state_is_object check (jsonb_typeof(state) = 'object'),
  constraint app_state_schema_version_positive check (schema_version > 0)
);

create or replace function public.gr_set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_gr_app_state_updated_at on public.app_state;
create trigger trg_gr_app_state_updated_at
before update on public.app_state
for each row execute function public.gr_set_updated_at();

alter table public.app_state enable row level security;
alter table public.app_state force row level security;

-- Remove policies antigas com os mesmos nomes, para permitir reexecução controlada.
drop policy if exists gr_app_state_select_own on public.app_state;
drop policy if exists gr_app_state_insert_own on public.app_state;
drop policy if exists gr_app_state_update_own on public.app_state;

create policy gr_app_state_select_own
on public.app_state for select to authenticated
using (owner_id = (select auth.uid()));

create policy gr_app_state_insert_own
on public.app_state for insert to authenticated
with check (owner_id = (select auth.uid()));

create policy gr_app_state_update_own
on public.app_state for update to authenticated
using (owner_id = (select auth.uid()))
with check (owner_id = (select auth.uid()));

revoke all on public.app_state from anon, public;
grant select, insert, update on public.app_state to authenticated;

-- Registro de auditoria: registra somente eventos de criação/alteração do estado,
-- sem copiar dados pessoais ou financeiros para o log.
create table if not exists public.audit_log (
  id bigint generated always as identity primary key,
  owner_id uuid not null references auth.users(id) on delete cascade,
  event text not null check (event in ('state_created','state_updated')),
  schema_version integer not null default 1,
  occurred_at timestamptz not null default now()
);

alter table public.audit_log enable row level security;
alter table public.audit_log force row level security;
drop policy if exists gr_audit_log_select_own on public.audit_log;
create policy gr_audit_log_select_own
on public.audit_log for select to authenticated
using (owner_id = (select auth.uid()));
revoke all on public.audit_log from anon, public;
grant select on public.audit_log to authenticated;

create or replace function public.gr_log_app_state_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.audit_log(owner_id,event,schema_version)
  values (new.owner_id, case when tg_op = 'INSERT' then 'state_created' else 'state_updated' end, new.schema_version);
  return new;
end;
$$;

drop trigger if exists trg_gr_app_state_audit on public.app_state;
create trigger trg_gr_app_state_audit
after insert or update on public.app_state
for each row execute function public.gr_log_app_state_change();

-- Importante: não crie políticas para anon nem habilite cadastro público.
-- Crie o usuário administrador manualmente em Authentication > Users.
-- Nunca exponha a chave service_role no navegador, no GitHub ou no Vercel.
