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
      where value is distinct from antes->key and key not in ('ultima_alteracao', 'alterado_por');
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

-- ultima_alteracao e alterado_por: resumo, no próprio cadastro, do que o histórico detalha
create or replace function private.marcar_alteracao() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if current_setting('app.restaurando', true) = '1' then return new; end if;
  if tg_op = 'UPDATE' then
    if new is not distinct from old then return new; end if;
  end if;
  new.ultima_alteracao := to_char(now() at time zone 'America/Sao_Paulo', 'YYYY-MM-DD HH24:MI:SS');
  new.alterado_por := coalesce((select email from auth.users where id = auth.uid()),
    nullif(current_setting('app.mesa_usuario', true), ''), 'SQL Editor / sistema');
  return new;
end $$;
revoke all on function private.marcar_alteracao() from public;
drop trigger if exists marcar_alteracao on public.beneficiarios;
create trigger marcar_alteracao before insert or update on public.beneficiarios
  for each row execute function private.marcar_alteracao();

-- mudança em reservas, entrevista ou entregas também conta como alteração do cadastro
create or replace function private.tocar_cadastro() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if current_setting('app.restaurando', true) = '1' then return null; end if;
  if tg_op = 'UPDATE' then
    -- nada mudou, ou só o CPF do titular (já marcado no cadastro)
    if to_jsonb(new) - 'beneficiario_cpf' = to_jsonb(old) - 'beneficiario_cpf' then return null; end if;
  end if;
  update public.beneficiarios set ultima_alteracao = ''
   where cpf = case when tg_op = 'DELETE' then old.beneficiario_cpf else new.beneficiario_cpf end;
  return null;
end $$;
revoke all on function private.tocar_cadastro() from public;
drop trigger if exists tocar_cadastro on public.reservas;
create trigger tocar_cadastro after insert or update or delete on public.reservas
  for each row execute function private.tocar_cadastro();
drop trigger if exists tocar_cadastro on public.entrevistas;
create trigger tocar_cadastro after insert or update or delete on public.entrevistas
  for each row execute function private.tocar_cadastro();
drop trigger if exists tocar_cadastro on public.entregas;
create trigger tocar_cadastro after insert or update or delete on public.entregas
  for each row execute function private.tocar_cadastro();

notify pgrst, 'reload schema';
commit;
