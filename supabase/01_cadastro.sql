-- Tabelas do cadastro. As regras de acesso estão em 02_acesso.sql.
-- Rode este arquivo inteiro no SQL Editor do Supabase. Pode ser rodado de novo sem perder dados.

begin;

create sequence if not exists public.beneficiarios_numero_seq;

create table if not exists public.beneficiarios (
  cpf text not null,
  numero integer not null default nextval('public.beneficiarios_numero_seq'::regclass),
  cpf_original text,
  tipo text,
  cid_2026 text,
  status text,
  classificacao text,
  regiao text,
  data_visita date,
  responsavel_visita text,
  nome text,
  rua_principal text,
  numero_referencia text,
  viela text,
  numero_casa text,
  referencia text,
  telefone text,
  alerta_mesa text,
  observacoes_internas text,
  ultima_alteracao text,
  alterado_por text,
  constraint beneficiarios_pkey PRIMARY KEY (cpf),
  constraint beneficiarios_numero_key UNIQUE (numero),
  constraint beneficiarios_cpf_check CHECK ((cpf ~ '^([0-9]{11}|PENDENTE-[0-9]{4})$'::text))
);

create table if not exists public.reservas (
  beneficiario_cpf text not null,
  ordem smallint not null,
  nome text,
  cpf text,
  constraint reservas_pkey PRIMARY KEY (beneficiario_cpf, ordem),
  constraint reservas_beneficiario_cpf_fkey FOREIGN KEY (beneficiario_cpf) REFERENCES public.beneficiarios(cpf) ON UPDATE CASCADE ON DELETE CASCADE
);

create table if not exists public.entrevistas (
  beneficiario_cpf text not null,
  apelido text,
  nome_mae text,
  data_nascimento date,
  estado_civil text,
  esta_trabalhando text,
  doenca_impede_trabalho text,
  ja_recebeu_cesta text,
  adultos_moram text,
  adultos_trabalham text,
  criancas_moram text,
  criancas_estudam text,
  tem_banheiro text,
  chove_dentro text,
  cama_para_todos text,
  tem_luz text,
  tem_agua_encanada text,
  doenca_grave_na_casa text,
  info_estrutura_saude text,
  eletrodomesticos text,
  casa_propria text,
  paga_aluguel text,
  paga_agua text,
  paga_luz text,
  recebe_auxilio text,
  alto_gasto_medicamentos text,
  paga_celular text,
  paga_internet_ou_tv text,
  paga_gas text,
  paga_internet text,
  tres_refeicoes text,
  precisa_cesta text,
  tipo_beneficiario text,
  avaliacao_entrevistador text,
  complemento_laudos_cid text,
  data_nascimento_original text,
  constraint entrevistas_pkey PRIMARY KEY (beneficiario_cpf),
  constraint entrevistas_beneficiario_cpf_fkey FOREIGN KEY (beneficiario_cpf) REFERENCES public.beneficiarios(cpf) ON UPDATE CASCADE ON DELETE CASCADE
);

create table if not exists public.entregas (
  beneficiario_cpf text not null,
  mes date not null,
  situacao text not null,
  constraint entregas_pkey PRIMARY KEY (beneficiario_cpf, mes),
  constraint entregas_beneficiario_cpf_fkey FOREIGN KEY (beneficiario_cpf) REFERENCES public.beneficiarios(cpf) ON UPDATE CASCADE ON DELETE CASCADE
);

-- colunas removidas (bancos criados por versões anteriores)
alter table public.beneficiarios
  drop column if exists motivo_alteracao, drop column if exists inicio, drop column if exists termino,
  drop column if exists nota_planilha;

alter sequence public.beneficiarios_numero_seq owned by public.beneficiarios.numero;
grant usage on sequence public.beneficiarios_numero_seq to authenticated;

alter table public.beneficiarios enable row level security;
revoke all on public.beneficiarios from anon, authenticated;
grant insert, select, update, delete on public.beneficiarios to authenticated;
alter table public.reservas enable row level security;
revoke all on public.reservas from anon, authenticated;
grant insert, select, update, delete on public.reservas to authenticated;
alter table public.entrevistas enable row level security;
revoke all on public.entrevistas from anon, authenticated;
grant insert, select, update, delete on public.entrevistas to authenticated;
alter table public.entregas enable row level security;
revoke all on public.entregas from anon, authenticated;
grant insert, select, update, delete on public.entregas to authenticated;

-- CPF vazio vira código provisório com o alerta "Atualizar CPF"; CPF real retira o alerta
CREATE OR REPLACE FUNCTION public.ajustar_cpf()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$ begin
  if new.cpf is null or btrim(new.cpf) = '' then new.cpf := 'PENDENTE-' || lpad(new.numero::text, 4, '0'); end if;
  if new.cpf like 'PENDENTE-%' then
    if coalesce(new.alerta_mesa,'') not like '%Atualizar CPF%' then
      new.alerta_mesa := concat_ws('; ', nullif(btrim(new.alerta_mesa),''), 'Atualizar CPF');
    end if;
  else
    new.alerta_mesa := nullif(btrim(regexp_replace(coalesce(new.alerta_mesa,''), '(; *)?Atualizar CPF', '', 'g'), '; '), '');
  end if;
  return new;
end $function$;
revoke all on function public.ajustar_cpf() from public, anon, authenticated;
drop trigger if exists ajustar_cpf on public.beneficiarios;
CREATE TRIGGER ajustar_cpf BEFORE INSERT OR UPDATE ON public.beneficiarios FOR EACH ROW EXECUTE FUNCTION public.ajustar_cpf();

notify pgrst, 'reload schema';
commit;
