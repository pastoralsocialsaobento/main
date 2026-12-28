-- Mesa de entregas por link temporário (mesa.html).
-- Rode este arquivo inteiro no SQL Editor do Supabase. Pode ser rodado de novo sem perder dados.
--
-- A mesa não tem login: quem protege os dados são estas funções. As tabelas continuam
-- fechadas para visitantes; cada função confere o código recebido e faz só uma operação.

begin;

create table if not exists public.mesa_sessoes (
  id          bigint generated always as identity primary key,
  nome        text not null,
  link_hash   bytea not null unique,   -- só o hash é guardado, nunca o código
  sessao_hash bytea unique,            -- preenchido no primeiro (e único) uso do link
  criado_em   timestamptz not null default now(),
  criado_por  uuid not null,
  expira      timestamptz not null,
  revogado    boolean not null default false
);

create table if not exists public.mesa_registro (
  id        bigint generated always as identity primary key,
  quando    timestamptz not null default now(),
  sessao_id bigint not null references public.mesa_sessoes (id),
  acao      text not null,
  numero    text,
  detalhe   jsonb
);

-- sem políticas de RLS: ninguém lê nem grava direto, só as funções abaixo
alter table public.mesa_sessoes enable row level security;
alter table public.mesa_registro enable row level security;
revoke all on public.mesa_sessoes, public.mesa_registro from anon, authenticated;

-- ---------- internas ----------
create or replace function public.mesa_hash(p text) returns bytea
language sql immutable set search_path = '' as
$$ select sha256(convert_to(coalesce(p, ''), 'UTF8')) $$;

-- 244 bits aleatórios, em 64 caracteres
create or replace function public.mesa_codigo() returns text
language sql volatile set search_path = '' as
$$ select replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '') $$;

-- sem acentos e em minúsculas, para a busca
create or replace function public.mesa_simples(p text) returns text
language sql immutable set search_path = '' as
$$ select translate(lower(coalesce(p, '')), 'áàâãäéèêëíìîïóòôõöúùûüçñÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇÑ',
                                            'aaaaaeeeeiiiiooooouuuucnaaaaaeeeeiiiiooooouuuucn') $$;

create or replace function public.mesa_exige_admin() returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if coalesce(auth.jwt() ->> 'aal', '') <> 'aal2' or not exists (
       select 1 from public.perfis p where p.id = auth.uid() and p.ativo and p.papel = 'admin') then
    raise exception 'Somente administradores, com verificação em duas etapas.' using errcode = '42501';
  end if;
end $$;

-- devolve o id da sessão válida ou interrompe com 'sessao_invalida';
-- guarda o nome do voluntário para o histórico
CREATE OR REPLACE FUNCTION public.mesa_validar(p_sessao text)
 RETURNS bigint
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v bigint; v_nome text;
begin
  select id, nome into v, v_nome from public.mesa_sessoes
   where sessao_hash = public.mesa_hash(p_sessao) and not revogado and expira > now();
  if v is null then raise exception 'sessao_invalida'; end if;
  perform set_config('app.mesa_usuario', 'Mesa: ' || v_nome, true);
  return v;
end $function$;

-- primeiro uso do link e nome do voluntário no histórico (requer 04_historico.sql)
alter table public.mesa_sessoes add column if not exists aberto_em timestamptz;
create schema if not exists private;

CREATE OR REPLACE FUNCTION private.nome_da_mesa()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if auth.uid() is null then
    new.usuario := coalesce(nullif(current_setting('app.mesa_usuario', true), ''), new.usuario);
  end if;
  return new;
end $function$;
drop trigger if exists nome_da_mesa on private.historico;
CREATE TRIGGER nome_da_mesa BEFORE INSERT ON private.historico FOR EACH ROW EXECUTE FUNCTION private.nome_da_mesa();

CREATE OR REPLACE FUNCTION private.marcar_abertura()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if old.sessao_hash is null and new.sessao_hash is not null then
    new.aberto_em := now();
  end if;
  return new;
end $function$;
drop trigger if exists marcar_abertura on public.mesa_sessoes;
CREATE TRIGGER marcar_abertura BEFORE UPDATE ON public.mesa_sessoes FOR EACH ROW EXECUTE FUNCTION private.marcar_abertura();

-- ---------- administrador ----------
create or replace function public.mesa_criar(p_nome text, p_horas int default 8) returns text
language plpgsql volatile security definer set search_path = '' as $$
declare v_link text := public.mesa_codigo();
begin
  perform public.mesa_exige_admin();
  if length(trim(coalesce(p_nome, ''))) = 0 then raise exception 'Informe o nome do voluntário.'; end if;
  if p_horas is null or p_horas not between 1 and 24 then raise exception 'Validade de 1 a 24 horas.'; end if;
  insert into public.mesa_sessoes (nome, link_hash, criado_por, expira)
  values (left(trim(p_nome), 60), public.mesa_hash(v_link), auth.uid(), now() + make_interval(hours => p_horas));
  return v_link;  -- única vez em que o código aparece
end $$;

create or replace function public.mesa_listar() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.mesa_exige_admin();
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'expira', expira,
                    'usado', sessao_hash is not null) order by id desc)
                     from public.mesa_sessoes where not revogado and expira > now()), '[]');
end $$;

-- sem id, encerra todas
create or replace function public.mesa_encerrar(p_id bigint default null) returns void
language plpgsql volatile security definer set search_path = '' as $$
begin
  perform public.mesa_exige_admin();
  update public.mesa_sessoes set revogado = true where not revogado and (p_id is null or id = p_id);
end $$;

-- ---------- mesa (visitante com código) ----------
-- troca o link, uma única vez, por um código de sessão que fica no aparelho
create or replace function public.mesa_entrar(p_link text) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare v_sessao text := public.mesa_codigo(); r public.mesa_sessoes;
begin
  update public.mesa_sessoes set sessao_hash = public.mesa_hash(v_sessao)
   where link_hash = public.mesa_hash(p_link) and sessao_hash is null and not revogado and expira > now()
  returning * into r;
  if r.id is null then return null; end if;
  return jsonb_build_object('sessao', v_sessao, 'nome', r.nome, 'expira', r.expira);
end $$;

create or replace function public.mesa_sair(p_sessao text) returns void
language sql volatile security definer set search_path = '' as
$$ update public.mesa_sessoes set revogado = true where sessao_hash = public.mesa_hash(p_sessao) $$;

-- até 6 algarismos: número exato; mais que isso: CPF; texto: nome (mínimo 3 letras). No máximo 30 resultados.
create or replace function public.mesa_buscar(p_sessao text, p_q text) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  v_q text := trim(coalesce(p_q, ''));
  v_d text := regexp_replace(v_q, '\D', '', 'g');
  v_num boolean := v_q ~ '^[0-9\s().-]+$' and v_d <> '';
  v_t text := public.mesa_simples(v_q);
  v_res jsonb;
begin
  perform public.mesa_validar(p_sessao);
  if not v_num and length(v_t) < 3 then return jsonb_build_object('total', 0, 'itens', '[]'::jsonb); end if;
  with achados as (
    select b.numero, b.nome,
           case when v_num then null else (
             select r.nome from public.reservas r
              where r.beneficiario_cpf = b.cpf and strpos(public.mesa_simples(r.nome), v_t) > 0
              order by r.ordem limit 1) end as reserva
      from public.beneficiarios b
     where case
       when v_num and length(v_d) <= 6 then b.numero::text = v_d
       when v_num then strpos(regexp_replace(b.cpf, '\D', '', 'g'), v_d) > 0
         or exists (select 1 from public.reservas r where r.beneficiario_cpf = b.cpf
                     and strpos(regexp_replace(coalesce(r.cpf, ''), '\D', '', 'g'), v_d) > 0)
       else strpos(public.mesa_simples(b.nome), v_t) > 0
         or exists (select 1 from public.reservas r where r.beneficiario_cpf = b.cpf
                     and strpos(public.mesa_simples(r.nome), v_t) > 0)
     end
  )
  select jsonb_build_object(
           'total', (select count(*) from achados),
           'itens', coalesce((select jsonb_agg(to_jsonb(x) order by x.numero)
                                from (select * from achados order by numero limit 30) x), '[]'::jsonb))
    into v_res;
  return v_res;
end $$;

create or replace function public.mesa_ficha(p_sessao text, p_numero text) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare v_id bigint := public.mesa_validar(p_sessao); v_res jsonb;
begin
  select jsonb_build_object(
    'beneficiario', jsonb_build_object('numero', b.numero, 'nome', b.nome, 'cpf', b.cpf, 'tipo', b.tipo,
                      'status', b.status, 'cid_2026', b.cid_2026, 'alerta_mesa', b.alerta_mesa),
    'reservas', coalesce((select jsonb_agg(jsonb_build_object('ordem', r.ordem, 'nome', r.nome, 'cpf', r.cpf))
                            from public.reservas r where r.beneficiario_cpf = b.cpf), '[]'),
    'entregas', coalesce((select jsonb_agg(left(e.mes::text, 10))
                            from public.entregas e where e.beneficiario_cpf = b.cpf), '[]'))
    into v_res
    from public.beneficiarios b where b.numero::text = p_numero;
  if v_res is null then raise exception 'Cadastro não encontrado.'; end if;
  insert into public.mesa_registro (sessao_id, acao, numero) values (v_id, 'consulta', p_numero);
  return v_res;
end $$;

-- p_reservas: [{"ordem":1,"nome":"...","cpf":"..."}]; nome e CPF vazios removem a reserva
create or replace function public.mesa_salvar_reservas(p_sessao text, p_numero text, p_reservas jsonb) returns void
language plpgsql volatile security definer set search_path = '' as $$
declare v_id bigint := public.mesa_validar(p_sessao); v_cpf text; x record; v_nome text; v_doc text; v_antes jsonb;
begin
  select b.cpf into v_cpf from public.beneficiarios b where b.numero::text = p_numero;
  if v_cpf is null then raise exception 'Cadastro não encontrado.'; end if;
  for x in select * from jsonb_to_recordset(p_reservas) as t(ordem int, nome text, cpf text) loop
    if x.ordem is null or x.ordem not in (1, 2) then raise exception 'Reserva inválida.'; end if;
    v_nome := nullif(left(trim(x.nome), 120), '');
    v_doc := nullif(left(trim(x.cpf), 30), '');
    select to_jsonb(r) into v_antes from public.reservas r where r.beneficiario_cpf = v_cpf and r.ordem = x.ordem;
    if v_nome is null and v_doc is null then
      delete from public.reservas r where r.beneficiario_cpf = v_cpf and r.ordem = x.ordem;
    elsif v_antes is null then
      insert into public.reservas (beneficiario_cpf, ordem, nome, cpf) values (v_cpf, x.ordem, v_nome, v_doc);
    else
      update public.reservas r set nome = v_nome, cpf = v_doc where r.beneficiario_cpf = v_cpf and r.ordem = x.ordem;
    end if;
    -- guarda o valor anterior, para poder desfazer
    insert into public.mesa_registro (sessao_id, acao, numero, detalhe)
    values (v_id, 'reserva', p_numero, jsonb_build_object('ordem', x.ordem, 'antes', v_antes, 'nome', v_nome, 'cpf', v_doc));
  end loop;
end $$;

-- só inclui a cesta do mês corrente (horário de São Paulo); nunca altera nem apaga
create or replace function public.mesa_entregar(p_sessao text, p_numero text, p_mes text) returns text
language plpgsql volatile security definer set search_path = '' as $$
declare
  v_id bigint := public.mesa_validar(p_sessao);
  v_mes date := date_trunc('month', now() at time zone 'America/Sao_Paulo')::date;
  b record;
begin
  if p_mes is distinct from to_char(v_mes, 'YYYY-MM-DD') then raise exception 'O mês mudou. Recarregue a página.'; end if;
  select cpf, status, alerta_mesa into b from public.beneficiarios where numero::text = p_numero for update;
  if b.cpf is null then raise exception 'Cadastro não encontrado.'; end if;
  if b.status is distinct from 'Ativo' then raise exception 'Cadastro inativo: não entregar.'; end if;
  if trim(coalesce(b.alerta_mesa, '')) <> '' then raise exception 'Alerta de mesa: não entregar.'; end if;
  if exists (select 1 from public.entregas e where e.beneficiario_cpf = b.cpf and left(e.mes::text, 10) = p_mes) then
    return 'ja';
  end if;
  insert into public.entregas (beneficiario_cpf, mes, situacao) values (b.cpf, v_mes, 'OK');
  insert into public.mesa_registro (sessao_id, acao, numero, detalhe)
  values (v_id, 'entrega', p_numero, jsonb_build_object('mes', p_mes));
  return 'ok';
end $$;

-- ---------- quem pode chamar o quê ----------
revoke all on function
  public.mesa_hash(text), public.mesa_codigo(), public.mesa_simples(text), public.mesa_exige_admin(),
  public.mesa_validar(text), public.mesa_criar(text, int), public.mesa_listar(), public.mesa_encerrar(bigint),
  public.mesa_entrar(text), public.mesa_sair(text), public.mesa_buscar(text, text), public.mesa_ficha(text, text),
  public.mesa_salvar_reservas(text, text, jsonb), public.mesa_entregar(text, text, text)
from public, anon, authenticated;

grant execute on function public.mesa_criar(text, int), public.mesa_listar(), public.mesa_encerrar(bigint)
  to authenticated;
grant execute on function public.mesa_entrar(text), public.mesa_sair(text), public.mesa_buscar(text, text),
  public.mesa_ficha(text, text), public.mesa_salvar_reservas(text, text, jsonb), public.mesa_entregar(text, text, text)
  to anon, authenticated;

notify pgrst, 'reload schema';
commit;
