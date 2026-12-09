create schema if not exists private;

create table if not exists private.novelis_ai_usage (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  action text not null check (
    action in (
      'continue',
      'rewrite',
      'proofread',
      'brainstorm',
      'outline',
      'critique',
      'consistency'
    )
  ),
  input_characters integer not null default 0 check (input_characters >= 0),
  created_at timestamptz not null default now(),
  unique (user_id, request_id)
);

create index if not exists idx_novelis_ai_usage_user_created
  on private.novelis_ai_usage (user_id, created_at desc);

alter table private.novelis_ai_usage enable row level security;

revoke all on schema private from public, anon, authenticated;
grant usage on schema private to service_role;
grant all on table private.novelis_ai_usage to service_role;
grant usage, select on all sequences in schema private to service_role;

create or replace function public.consume_novelis_ai_quota(
  p_user_id uuid,
  p_request_id uuid,
  p_action text,
  p_input_characters integer,
  p_daily_limit integer
)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_used integer;
begin
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(p_user_id::text, 0)
  );

  select count(*)::integer
    into v_used
    from private.novelis_ai_usage
   where user_id = p_user_id
     and created_at >= now() - interval '24 hours';

  if v_used >= greatest(p_daily_limit, 1) then
    return pg_catalog.jsonb_build_object(
      'allowed', false,
      'used', v_used
    );
  end if;

  insert into private.novelis_ai_usage (
    user_id,
    request_id,
    action,
    input_characters
  )
  values (
    p_user_id,
    p_request_id,
    p_action,
    greatest(p_input_characters, 0)
  );

  return pg_catalog.jsonb_build_object(
    'allowed', true,
    'used', v_used + 1
  );
end;
$$;

revoke all on function public.consume_novelis_ai_quota(uuid, uuid, text, integer, integer)
  from public, anon, authenticated;
grant execute on function public.consume_novelis_ai_quota(uuid, uuid, text, integer, integer)
  to service_role;
