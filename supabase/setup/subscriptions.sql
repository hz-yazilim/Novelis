-- Novelis Google Play subscription entitlements.
-- The client can read its own entitlement; only the verified Edge Function can write it.

create table if not exists public.novelis_entitlements (
  owner_id uuid primary key references auth.users(id) on delete cascade,
  product_id text not null check (
    product_id in ('novelis_pro_monthly', 'novelis_pro_yearly')
  ),
  purchase_token_hash text not null unique,
  subscription_state text not null,
  expires_at timestamptz not null,
  auto_renew boolean not null default false,
  acknowledged boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_novelis_entitlements_expiry
  on public.novelis_entitlements(expires_at);

alter table public.novelis_entitlements enable row level security;

drop policy if exists "Novelis entitlement owner read" on public.novelis_entitlements;
create policy "Novelis entitlement owner read"
  on public.novelis_entitlements
  for select
  to authenticated
  using (owner_id = (select auth.uid()));

revoke all on public.novelis_entitlements from anon, authenticated;
grant select on public.novelis_entitlements to authenticated;
grant all on public.novelis_entitlements to service_role;
