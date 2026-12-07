create table if not exists public.kora_partidas (
    user_id uuid primary key references auth.users(id) on delete cascade,
    revision integer not null default 1 check (revision > 0),
    progreso jsonb not null check (jsonb_typeof(progreso) = 'object' and pg_column_size(progreso) <= 65536),
    updated_at timestamptz not null default now()
);

alter table public.kora_partidas enable row level security;
revoke all on public.kora_partidas from anon, authenticated;
grant select, insert, update on public.kora_partidas to authenticated;

drop policy if exists kora_partida_propia on public.kora_partidas;
create policy kora_partida_propia on public.kora_partidas
for all to authenticated
using (auth.uid() = user_id and (auth.jwt()->>'aal') = 'aal2')
with check (auth.uid() = user_id and (auth.jwt()->>'aal') = 'aal2');
