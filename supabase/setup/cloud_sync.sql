-- Novelis cloud synchronization schema.
-- Apply once in the Supabase SQL Editor. Every row is owned by the authenticated user.

create table if not exists public.novelis_projects (
  id uuid primary key,
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null,
  description text not null default '',
  project_type text not null check (project_type in ('fiction', 'nonfiction')),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  archived_at timestamptz,
  deleted_at timestamptz,
  unique (owner_id, id)
);

create table if not exists public.novelis_chapters (
  id uuid primary key,
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  project_id uuid not null,
  title text not null,
  body text not null default '',
  sort_order integer not null,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  unique (owner_id, project_id, id),
  foreign key (owner_id, project_id)
    references public.novelis_projects(owner_id, id) on delete cascade
);

create index if not exists idx_novelis_chapters_project_order
  on public.novelis_chapters(owner_id, project_id, sort_order);

create table if not exists public.novelis_revisions (
  id uuid primary key,
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  project_id uuid not null,
  chapter_id uuid not null,
  body_snapshot text not null,
  word_count integer not null,
  created_at timestamptz not null,
  foreign key (owner_id, project_id)
    references public.novelis_projects(owner_id, id) on delete cascade,
  foreign key (owner_id, project_id, chapter_id)
    references public.novelis_chapters(owner_id, project_id, id) on delete cascade
);

create index if not exists idx_novelis_revisions_chapter_date
  on public.novelis_revisions(owner_id, chapter_id, created_at desc);

create table if not exists public.novelis_characters (
  id uuid primary key,
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  project_id uuid not null,
  name text not null,
  role text not null default '',
  description text not null default '',
  traits text not null default '',
  backstory text not null default '',
  created_at timestamptz not null,
  updated_at timestamptz not null,
  unique (owner_id, project_id, id),
  foreign key (owner_id, project_id)
    references public.novelis_projects(owner_id, id) on delete cascade
);

create table if not exists public.novelis_character_relationships (
  id uuid primary key,
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  project_id uuid not null,
  from_character_id uuid not null,
  to_character_id uuid not null,
  relationship_type text not null,
  description text not null default '',
  created_at timestamptz not null,
  updated_at timestamptz not null,
  check (from_character_id <> to_character_id),
  unique (owner_id, from_character_id, to_character_id, relationship_type),
  foreign key (owner_id, project_id)
    references public.novelis_projects(owner_id, id) on delete cascade,
  foreign key (owner_id, project_id, from_character_id)
    references public.novelis_characters(owner_id, project_id, id) on delete cascade,
  foreign key (owner_id, project_id, to_character_id)
    references public.novelis_characters(owner_id, project_id, id) on delete cascade
);

create table if not exists public.novelis_sources (
  id uuid primary key,
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  project_id uuid not null,
  source_type text not null check (
    source_type in ('book', 'article', 'website', 'report', 'other')
  ),
  title text not null,
  author text not null default '',
  publisher text not null default '',
  publication_year integer,
  url text not null default '',
  accessed_at text not null default '',
  notes text not null default '',
  created_at timestamptz not null,
  updated_at timestamptz not null,
  foreign key (owner_id, project_id)
    references public.novelis_projects(owner_id, id) on delete cascade
);

create table if not exists public.novelis_world_notes (
  id uuid primary key,
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  project_id uuid not null,
  category text not null check (
    category in ('place', 'organization', 'rule', 'object', 'culture', 'other')
  ),
  title text not null,
  content text not null default '',
  created_at timestamptz not null,
  updated_at timestamptz not null,
  foreign key (owner_id, project_id)
    references public.novelis_projects(owner_id, id) on delete cascade
);

create table if not exists public.novelis_timeline_events (
  id uuid primary key,
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  project_id uuid not null,
  title text not null,
  story_date text not null default '',
  description text not null default '',
  sort_order integer not null default 0,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  foreign key (owner_id, project_id)
    references public.novelis_projects(owner_id, id) on delete cascade
);

create table if not exists public.novelis_sync_tombstones (
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  entity_type text not null check (
    entity_type in (
      'chapter',
      'character',
      'relationship',
      'source',
      'world_note',
      'timeline_event'
    )
  ),
  record_id uuid not null,
  project_id uuid not null,
  deleted_at timestamptz not null,
  primary key (owner_id, entity_type, record_id)
);

create index if not exists idx_novelis_tombstones_owner_deleted
  on public.novelis_sync_tombstones(owner_id, deleted_at desc);

do $$
declare
  table_name text;
begin
  foreach table_name in array array[
    'novelis_projects',
    'novelis_chapters',
    'novelis_revisions',
    'novelis_characters',
    'novelis_character_relationships',
    'novelis_sources',
    'novelis_world_notes',
    'novelis_timeline_events',
    'novelis_sync_tombstones'
  ]
  loop
    execute format('alter table public.%I enable row level security', table_name);
    execute format(
      'drop policy if exists "Novelis owner access" on public.%I',
      table_name
    );
    execute format(
      'create policy "Novelis owner access" on public.%I for all to authenticated using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()))',
      table_name
    );
    execute format(
      'grant select, insert, update, delete on public.%I to authenticated',
      table_name
    );
  end loop;
end;
$$;
