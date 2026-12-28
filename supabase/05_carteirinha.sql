-- Consulta pública da carteirinha (carteirinhas.html).
-- Rode este arquivo inteiro no SQL Editor do Supabase. Pode ser rodado de novo sem perder dados.

begin;

create schema if not exists private;

create table if not exists private.tentativas_carteirinha (
  ip text not null,
  quando timestamp with time zone not null default now()
);
alter table private.tentativas_carteirinha enable row level security;

CREATE OR REPLACE FUNCTION public.carteirinha(p_cpf text)
 RETURNS json
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_cpf text := regexp_replace(coalesce(p_cpf, ''), '\D', '', 'g');
  h json := nullif(current_setting('request.headers', true), '')::json;
  v_ip text := coalesce(h->>'cf-connecting-ip', split_part(h->>'x-forwarded-for', ',', 1), '?');
  r json;
begin
  delete from private.tentativas_carteirinha where quando < now() - interval '1 hour';
  -- no máximo 3 CPFs errados por hora, por endereço de rede
  if (select count(*) from private.tentativas_carteirinha where ip = v_ip) >= 3 then
    return json_build_object('bloqueado', true);
  end if;
  -- só devolve os campos listados aqui
  select json_build_object(
    'numero', b.numero, 'nome', b.nome, 'tipo', b.tipo, 'status', b.status, -- o CID não sai do banco: só a situação do laudo
    'laudo', case when nullif(btrim(b.cid_2026), '') is not null then 'ok'
                  when lower(btrim(b.tipo)) = 'enfermo' then 'pendente' end,
    'reservas', (select coalesce(json_agg(json_build_object('ordem', x.ordem, 'nome', x.nome,
        'cpf', case when length(regexp_replace(x.cpf, '\D', '', 'g')) = 11
            then left(regexp_replace(x.cpf, '\D', '', 'g'), 3) || '.***.***-' || right(regexp_replace(x.cpf, '\D', '', 'g'), 2) end)
        order by x.ordem), '[]') from public.reservas x where x.beneficiario_cpf = b.cpf),
    'entregas', (select coalesce(json_agg(e.mes order by e.mes), '[]') from public.entregas e
        where e.beneficiario_cpf = b.cpf and e.mes > current_date - interval '12 months'))
  into r
  from public.beneficiarios b
  where length(v_cpf) = 11 and b.cpf = v_cpf;
  if r is null then insert into private.tentativas_carteirinha (ip) values (v_ip); end if;
  return r;
end $function$;
revoke all on function public.carteirinha(p_cpf text) from public, anon, authenticated;
grant execute on function public.carteirinha(p_cpf text) to anon, authenticated;

notify pgrst, 'reload schema';
commit;
