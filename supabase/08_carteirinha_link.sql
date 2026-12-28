-- Carteirinha por link fixo (carteirinha.html#codigo), para QR code.
-- Rode este arquivo inteiro no SQL Editor do Supabase. Pode ser rodado de novo sem trocar os códigos.
--
-- Quem tem o link vê a carteirinha: o código funciona como uma senha.
-- Os códigos são ligados ao número do cadastro, que não muda (o CPF pode ser corrigido).

begin;

create schema if not exists private;

-- sem chave estrangeira de propósito: a restauração do backup apaga e recria os cadastros,
-- e os QR codes já impressos precisam continuar valendo
create table if not exists private.carteirinha_codigos (
  numero    integer primary key,
  codigo    text not null unique default substr(replace(gen_random_uuid()::text, '-', ''), 1, 20),
  criado_em timestamptz not null default now()
);
alter table private.carteirinha_codigos enable row level security;

-- todo cadastro novo ganha um código
create or replace function private.criar_codigo_carteirinha() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into private.carteirinha_codigos (numero) values (new.numero) on conflict (numero) do nothing;
  return null;
end $$;
revoke all on function private.criar_codigo_carteirinha() from public;

drop trigger if exists criar_codigo_carteirinha on public.beneficiarios;
create trigger criar_codigo_carteirinha after insert on public.beneficiarios
  for each row execute function private.criar_codigo_carteirinha();

insert into private.carteirinha_codigos (numero)
select numero from public.beneficiarios on conflict (numero) do nothing;

-- mesmos campos da função carteirinha; o CPF do titular e o das reservas saem mascarados, sem o CID
create or replace function public.carteirinha_por_codigo(p_codigo text) returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'numero', b.numero, 'nome', b.nome, 'tipo', b.tipo, 'status', b.status,
    'cpf', case when b.cpf ~ '^[0-9]{11}$' then left(b.cpf, 3) || '.***.***-' || right(b.cpf, 2) end,
    'laudo', case when nullif(btrim(b.cid_2026), '') is not null then 'ok'
                  when lower(btrim(b.tipo)) = 'enfermo' then 'pendente' end,
    'reservas', (select coalesce(json_agg(json_build_object('ordem', x.ordem, 'nome', x.nome,
        'cpf', case when length(regexp_replace(x.cpf, '\D', '', 'g')) = 11
            then left(regexp_replace(x.cpf, '\D', '', 'g'), 3) || '.***.***-' || right(regexp_replace(x.cpf, '\D', '', 'g'), 2) end)
        order by x.ordem), '[]') from public.reservas x where x.beneficiario_cpf = b.cpf),
    'entregas', (select coalesce(json_agg(e.mes order by e.mes), '[]') from public.entregas e
        where e.beneficiario_cpf = b.cpf and e.mes > current_date - interval '12 months'))
  from private.carteirinha_codigos c
  join public.beneficiarios b on b.numero = c.numero
  where c.codigo = p_codigo
$$;
revoke all on function public.carteirinha_por_codigo(text) from public, anon, authenticated;
grant execute on function public.carteirinha_por_codigo(text) to anon, authenticated;

notify pgrst, 'reload schema';
commit;

-- ---------- uso no SQL Editor ----------
-- Lista dos links, para gerar os QR codes:
--   select b.numero, b.nome, 'https://pastoralsocialsaobento.github.io/main/carteirinha#' || c.codigo as link
--     from private.carteirinha_codigos c join public.beneficiarios b using (numero) order by b.numero;
--
-- Trocar o código de um cadastro (link perdido ou repassado); o QR antigo deixa de funcionar:
--   update private.carteirinha_codigos
--      set codigo = substr(replace(gen_random_uuid()::text, '-', ''), 1, 20), criado_em = now() where numero = 0;
