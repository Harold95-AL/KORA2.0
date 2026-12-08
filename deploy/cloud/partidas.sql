begin;

create table if not exists public.kora_partidas (
    user_id uuid primary key references auth.users(id) on delete cascade,
    revision integer not null default 1 check (revision > 0),
    progreso jsonb not null check (jsonb_typeof(progreso) = 'object' and pg_column_size(progreso) <= 65536),
    updated_at timestamptz not null default now()
);

alter table public.kora_partidas enable row level security;
revoke all on public.kora_partidas from anon, authenticated;
grant select on public.kora_partidas to authenticated;
grant insert (user_id, revision, progreso) on public.kora_partidas to authenticated;
-- Mantiene compatibilidad con clientes anteriores. El trigger asigna la fecha real.
grant update (revision, progreso, updated_at) on public.kora_partidas to authenticated;

drop policy if exists kora_partida_propia on public.kora_partidas;
create policy kora_partida_propia on public.kora_partidas
for all to authenticated
using (auth.uid() = user_id and (auth.jwt()->>'aal') = 'aal2')
with check (auth.uid() = user_id and (auth.jwt()->>'aal') = 'aal2');

drop policy if exists kora_partida_sesion_verificada on public.kora_partidas;
create policy kora_partida_sesion_verificada on public.kora_partidas
as restrictive for all to authenticated
using (auth.uid() = user_id and (auth.jwt()->>'aal') = 'aal2')
with check (auth.uid() = user_id and (auth.jwt()->>'aal') = 'aal2');

create or replace function public.kora_validar_partida()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
    seccion numeric;
begin
    if tg_op = 'INSERT' then
        if new.revision <> 1 then
            raise exception 'La revisión inicial debe ser 1' using errcode = '23514';
        end if;
    elsif new.revision <= old.revision or new.revision - old.revision <> 1 then
        raise exception 'La revisión debe avanzar de una en una' using errcode = '23514';
    end if;

    if jsonb_typeof(new.progreso) is distinct from 'object'
        or octet_length(new.progreso::text) > 65536
        or (new.progreso->'version') is distinct from '1'::jsonb
        or jsonb_typeof(new.progreso->'section') is distinct from 'number'
        or jsonb_typeof(new.progreso->'checkpoints') is distinct from 'object'
        or jsonb_typeof(new.progreso->'mechanisms') is distinct from 'object'
        or jsonb_typeof(new.progreso->'completed') is distinct from 'array'
        or jsonb_typeof(new.progreso->'flags') is distinct from 'object'
        or jsonb_typeof(new.progreso->'records') is distinct from 'object' then
        raise exception 'Formato de partida incompatible' using errcode = '23514';
    end if;
    seccion := (new.progreso->>'section')::numeric;
    if seccion < -1 or seccion > 11 or trunc(seccion) <> seccion then
        raise exception 'Sección de partida inválida' using errcode = '23514';
    end if;
    new.updated_at := statement_timestamp();
    return new;
end;
$$;

revoke all on function public.kora_validar_partida() from public, anon, authenticated;
drop trigger if exists kora_validar_partida on public.kora_partidas;
create trigger kora_validar_partida
before insert or update on public.kora_partidas
for each row execute function public.kora_validar_partida();

commit;
