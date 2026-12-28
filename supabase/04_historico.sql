-- Histórico de alterações: quem mudou o quê e quando (só pelo painel do Supabase).
-- Rode este arquivo inteiro no SQL Editor do Supabase. Pode ser rodado de novo sem perder dados.

begin;

create schema if not exists private;

create table if not exists private.historico (
  id bigint generated always as identity,
  quando timestamp with time zone not null default now(),
  usuario text not null,
  tabela text not null,
  acao text not null,
  registro text,
  dados jsonb,
  constraint historico_pkey PRIMARY KEY (id)
);
alter table private.historico enable row level security;

CREATE OR REPLACE FUNCTION private.registrar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  antes jsonb := case when tg_op <> 'INSERT' then to_jsonb(old) end;
  depois jsonb := case when tg_op <> 'DELETE' then to_jsonb(new) end;
  atual jsonb := coalesce(depois, antes);
  mudou jsonb := atual;
begin
  if tg_op = 'UPDATE' then
    select jsonb_object_agg(key, jsonb_build_object('antes', antes->key, 'depois', value))
      into mudou
      from jsonb_each(depois)
      where value is distinct from antes->key;
    if mudou is null then return null; end if;
  end if;
  insert into private.historico (usuario, tabela, acao, registro, dados)
  values (
    coalesce((select email from auth.users where id = auth.uid()), 'SQL Editor / sistema'),
    tg_table_name, tg_op,
    coalesce(atual->>'cpf', atual->>'beneficiario_cpf', atual->>'email'),
    mudou);
  return null;
end $function$;

drop trigger if exists historico on public.beneficiarios;
CREATE TRIGGER historico AFTER INSERT OR DELETE OR UPDATE ON public.beneficiarios FOR EACH ROW EXECUTE FUNCTION private.registrar();

drop trigger if exists historico on public.reservas;
CREATE TRIGGER historico AFTER INSERT OR DELETE OR UPDATE ON public.reservas FOR EACH ROW EXECUTE FUNCTION private.registrar();

drop trigger if exists historico on public.entrevistas;
CREATE TRIGGER historico AFTER INSERT OR DELETE OR UPDATE ON public.entrevistas FOR EACH ROW EXECUTE FUNCTION private.registrar();

drop trigger if exists historico on public.entregas;
CREATE TRIGGER historico AFTER INSERT OR DELETE OR UPDATE ON public.entregas FOR EACH ROW EXECUTE FUNCTION private.registrar();

drop trigger if exists historico on public.perfis;
CREATE TRIGGER historico AFTER INSERT OR DELETE OR UPDATE ON public.perfis FOR EACH ROW EXECUTE FUNCTION private.registrar();

notify pgrst, 'reload schema';
commit;
