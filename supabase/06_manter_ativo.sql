-- Chamada periódica para o projeto gratuito não ser pausado por inatividade.
-- Rode este arquivo inteiro no SQL Editor do Supabase. Pode ser rodado de novo sem perder dados.

begin;

create schema if not exists private;

create table if not exists private.batimento (
  id boolean not null default true,
  ultimo timestamp with time zone not null default now(),
  constraint batimento_pkey PRIMARY KEY (id),
  constraint batimento_id_check CHECK (id)
);
alter table private.batimento enable row level security;

CREATE OR REPLACE FUNCTION public.manter_ativo()
 RETURNS timestamp with time zone
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ insert into private.batimento (id, ultimo) values (true, now())
   on conflict (id) do update set ultimo = excluded.ultimo
   returning ultimo $function$;
revoke all on function public.manter_ativo() from public, anon, authenticated;
grant execute on function public.manter_ativo() to anon, authenticated;

notify pgrst, 'reload schema';
commit;
