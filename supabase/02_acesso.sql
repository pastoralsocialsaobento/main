-- Usuários, papéis e regras de acesso (RLS).
-- Rode este arquivo inteiro no SQL Editor do Supabase. Pode ser rodado de novo sem perder dados.
--
-- Primeiro administrador: crie o login em Authentication > Users e rode, trocando o e-mail:
--   update public.perfis set papel = 'admin', ativo = true where email = 'pessoa@exemplo.com';

begin;

create schema if not exists private;
grant usage on schema private to authenticated;

create table if not exists public.perfis (
  id uuid not null,
  email text,
  nome text,
  papel text not null default 'usuario'::text,
  ativo boolean not null default false,
  criado_em timestamp with time zone not null default now(),
  constraint perfis_pkey PRIMARY KEY (id),
  constraint perfis_papel_check CHECK ((papel = ANY (ARRAY['admin'::text, 'usuario'::text]))),
  constraint perfis_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE
);
alter table public.perfis enable row level security;
revoke all on public.perfis from anon, authenticated;
grant select on public.perfis to authenticated;
grant update (nome, papel, ativo) on public.perfis to authenticated;

-- todo login novo nasce inativo
CREATE OR REPLACE FUNCTION private.novo_usuario()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ begin insert into public.perfis (id, email) values (new.id, new.email); return new; end $function$;
revoke all on function private.novo_usuario() from public, anon, authenticated;
drop trigger if exists criar_perfil on auth.users;
CREATE TRIGGER criar_perfil AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION private.novo_usuario();

-- Hoje só administrador com verificação em duas etapas (aal2) acessa o cadastro:
-- usuario_ativo() apenas repete admin(), e o papel 'usuario' não vê dados.
CREATE OR REPLACE FUNCTION private.admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists(select 1 from public.perfis where id = auth.uid() and ativo
    and papel = 'admin' and coalesce(auth.jwt()->>'aal', '') = 'aal2')
$function$;
revoke all on function private.admin() from public, anon, authenticated;
grant execute on function private.admin() to authenticated;
CREATE OR REPLACE FUNCTION private.usuario_ativo()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.admin()
$function$;
revoke all on function private.usuario_ativo() from public, anon, authenticated;
grant execute on function private.usuario_ativo() to authenticated;

drop policy if exists perfis_alterar on public.perfis;
create policy perfis_alterar on public.perfis for update to authenticated
  using ((private.admin() AND (id <> auth.uid())))
  with check ((private.admin() AND (id <> auth.uid())));
drop policy if exists perfis_ler on public.perfis;
create policy perfis_ler on public.perfis for select to authenticated
  using (((id = auth.uid()) OR private.admin()));

drop policy if exists alterar on public.beneficiarios;
create policy alterar on public.beneficiarios for update to authenticated
  using (private.usuario_ativo())
  with check (private.usuario_ativo());
drop policy if exists excluir on public.beneficiarios;
create policy excluir on public.beneficiarios for delete to authenticated
  using (private.admin());
drop policy if exists incluir on public.beneficiarios;
create policy incluir on public.beneficiarios for insert to authenticated
  with check (private.usuario_ativo());
drop policy if exists ler on public.beneficiarios;
create policy ler on public.beneficiarios for select to authenticated
  using (private.usuario_ativo());

drop policy if exists alterar on public.reservas;
create policy alterar on public.reservas for update to authenticated
  using (private.usuario_ativo())
  with check (private.usuario_ativo());
drop policy if exists excluir on public.reservas;
create policy excluir on public.reservas for delete to authenticated
  using (private.usuario_ativo());
drop policy if exists incluir on public.reservas;
create policy incluir on public.reservas for insert to authenticated
  with check (private.usuario_ativo());
drop policy if exists ler on public.reservas;
create policy ler on public.reservas for select to authenticated
  using (private.usuario_ativo());

drop policy if exists alterar on public.entrevistas;
create policy alterar on public.entrevistas for update to authenticated
  using (private.usuario_ativo())
  with check (private.usuario_ativo());
drop policy if exists excluir on public.entrevistas;
create policy excluir on public.entrevistas for delete to authenticated
  using (private.admin());
drop policy if exists incluir on public.entrevistas;
create policy incluir on public.entrevistas for insert to authenticated
  with check (private.usuario_ativo());
drop policy if exists ler on public.entrevistas;
create policy ler on public.entrevistas for select to authenticated
  using (private.usuario_ativo());

drop policy if exists alterar on public.entregas;
create policy alterar on public.entregas for update to authenticated
  using (private.usuario_ativo())
  with check (private.usuario_ativo());
drop policy if exists excluir on public.entregas;
create policy excluir on public.entregas for delete to authenticated
  using (private.usuario_ativo());
drop policy if exists incluir on public.entregas;
create policy incluir on public.entregas for insert to authenticated
  with check (private.usuario_ativo());
drop policy if exists ler on public.entregas;
create policy ler on public.entregas for select to authenticated
  using (private.usuario_ativo());

notify pgrst, 'reload schema';
commit;
