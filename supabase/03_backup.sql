-- Backup no próprio banco e restauração (somente admin).
-- Rode este arquivo inteiro no SQL Editor do Supabase. Pode ser rodado de novo sem perder dados.
--
-- Este arquivo cria a estrutura, mas NÃO copia dados: não há rotina automática de atualização do backup.

begin;

create schema if not exists backup;
create schema if not exists antes_restauracao;
revoke all on schema backup, antes_restauracao from public, anon, authenticated;

create table if not exists backup.beneficiarios as table public.beneficiarios with no data;
create table if not exists antes_restauracao.beneficiarios (like public.beneficiarios);
alter table backup.beneficiarios enable row level security;
alter table antes_restauracao.beneficiarios enable row level security;

create table if not exists backup.reservas as table public.reservas with no data;
create table if not exists antes_restauracao.reservas (like public.reservas);
alter table backup.reservas enable row level security;
alter table antes_restauracao.reservas enable row level security;

create table if not exists backup.entrevistas as table public.entrevistas with no data;
create table if not exists antes_restauracao.entrevistas (like public.entrevistas);
alter table backup.entrevistas enable row level security;
alter table antes_restauracao.entrevistas enable row level security;

create table if not exists backup.entregas as table public.entregas with no data;
create table if not exists antes_restauracao.entregas (like public.entregas);
alter table backup.entregas enable row level security;
alter table antes_restauracao.entregas enable row level security;

-- colunas removidas: as cópias precisam ter as mesmas colunas, na mesma ordem
alter table backup.beneficiarios
  drop column if exists motivo_alteracao, drop column if exists inicio, drop column if exists termino,
  drop column if exists nota_planilha;
alter table antes_restauracao.beneficiarios
  drop column if exists motivo_alteracao, drop column if exists inicio, drop column if exists termino,
  drop column if exists nota_planilha;

create table if not exists backup.info (
  criado_em timestamp with time zone not null
);
alter table backup.info enable row level security;

CREATE OR REPLACE FUNCTION public.info_backup()
 RETURNS json
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin
  if not private.admin() then raise exception 'Somente administradores' using errcode = '42501'; end if;
  return json_build_object('criado_em', (select criado_em from backup.info),
    'no_backup', (select count(*) from backup.beneficiarios), 'atual', (select count(*) from public.beneficiarios));
end $function$;
revoke all on function public.info_backup() from public, anon, authenticated;
grant execute on function public.info_backup() to authenticated;

CREATE OR REPLACE FUNCTION public.restaurar_backup()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare t text; n integer; begin
  if not private.admin() then raise exception 'Somente administradores' using errcode = '42501'; end if;
  if not exists (select 1 from backup.beneficiarios) then raise exception 'O backup está vazio'; end if;
  -- restaurar não conta como alteração: preserva ultima_alteracao e alterado_por
  perform set_config('app.restaurando', '1', true);
  lock table public.beneficiarios, public.reservas, public.entrevistas, public.entregas in exclusive mode;
  -- guarda o estado atual, para poder desfazer a restauração
  foreach t in array array['beneficiarios','reservas','entrevistas','entregas'] loop
    execute format('delete from antes_restauracao.%I where true', t);
    execute format('insert into antes_restauracao.%I select * from public.%I', t, t);
  end loop;
  alter table public.beneficiarios disable trigger ajustar_cpf;
  delete from public.beneficiarios where true;  -- apaga também reservas, entrevistas e entregas
  foreach t in array array['beneficiarios','reservas','entrevistas','entregas'] loop
    execute format('insert into public.%I select * from backup.%I', t, t);
  end loop;
  alter table public.beneficiarios enable trigger ajustar_cpf;
  select count(*) into n from public.beneficiarios;
  -- números já usados não são reaproveitados
  perform setval('public.beneficiarios_numero_seq', greatest((select max(numero) from public.beneficiarios),
    (select last_value from public.beneficiarios_numero_seq)));
  return n;
end $function$;
revoke all on function public.restaurar_backup() from public, anon, authenticated;
grant execute on function public.restaurar_backup() to authenticated;

notify pgrst, 'reload schema';
commit;
