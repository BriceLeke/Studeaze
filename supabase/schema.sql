-- Enable pgvector extension for Gemini embeddings (768 dimensions for text-embedding-004 / 3072 for gemini-embedding-001; adjust vector dimension to match your active model)
create extension if not exists vector;

create table if not exists public.document_sections (
  id uuid primary key default gen_random_uuid(),
  document_id text not null,
  content text not null,
  metadata jsonb not null default '{}'::jsonb,
  embedding vector(768) not null,
  created_at timestamptz not null default now()
);

create index if not exists document_sections_user_idx
  on public.document_sections ((metadata->>'userId'));

alter table public.document_sections enable row level security;

-- NOTE: Because Studeaze authenticates users with Firebase Auth, route production writes/reads
-- through the Supabase Edge Function (`supabase/functions/ai-proxy`) using the service role key
-- after verifying the Firebase ID token, and restrict direct anon access:
drop policy if exists "Deny direct anon access" on public.document_sections;
create policy "Deny direct anon access"
  on public.document_sections
  for all
  using (false)
  with check (false);

-- User-scoped similarity search RPC
create or replace function public.match_document_sections (
  query_embedding vector(768),
  match_threshold float,
  match_count int,
  filter_user_id text default null
)
returns table (
  id uuid,
  document_id text,
  content text,
  metadata jsonb,
  similarity float
)
language sql stable
as $$
  select
    ds.id,
    ds.document_id,
    ds.content,
    ds.metadata,
    1 - (ds.embedding <=> query_embedding) as similarity
  from public.document_sections ds
  where (filter_user_id is null or ds.metadata->>'userId' = filter_user_id)
    and 1 - (ds.embedding <=> query_embedding) > match_threshold
  order by ds.embedding <=> query_embedding
  limit match_count;
$$;
