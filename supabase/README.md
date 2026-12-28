# Banco de dados (Supabase)

Estrutura do banco do Cadastro da Pastoral Social: tabelas, funções e regras de acesso.
**Aqui não há dados.** Nunca inclua neste repositório planilhas, exportações, e-mails de usuários, senhas ou chaves secretas.

## Arquivos e ordem de execução

| Ordem | Arquivo | Conteúdo |
|---|---|---|
| 1 | `01_cadastro.sql` | beneficiários, reservas, entrevistas, entregas e ajuste de CPF |
| 2 | `02_acesso.sql` | perfis, verificação em duas etapas e regras de acesso |
| 3 | `03_backup.sql` | tabelas de backup e restauração |
| 4 | `04_historico.sql` | histórico de alterações |
| 5 | `05_carteirinha.sql` | consulta pública por CPF |
| 6 | `06_manter_ativo.sql` | chamada contra a pausa por inatividade |
| 7 | `07_mesa.sql` | mesa de entregas por link temporário |
| 8 | `08_carteirinha_link.sql` | carteirinha por link fixo, para QR code |

A ordem importa: cada arquivo pode depender dos anteriores.

## Como usar

1. No painel do Supabase, abra o **SQL Editor**.
2. Cole o conteúdo de um arquivo inteiro e clique em **Run**.
3. Em um projeto novo, repita para todos, na ordem acima.

Os arquivos podem ser rodados de novo: criam o que falta e atualizam funções, regras e gatilhos.
Eles **não** alteram colunas de tabelas que já existem. Para mudar uma coluna, escreva o `alter table`
e atualize o arquivo correspondente.

## Tabelas

| Tabela | Conteúdo |
|---|---|
| `public.beneficiarios` | cadastro principal, identificado pelo CPF |
| `public.reservas` | até duas pessoas autorizadas por cadastro |
| `public.entrevistas` | questionário social |
| `public.entregas` | uma linha por cadastro e mês entregue |
| `public.perfis` | papel e situação de cada usuário |
| `public.mesa_sessoes`, `public.mesa_registro` | links da mesa e ações feitas por eles |
| `private.historico` | quem alterou o quê e quando |
| `private.tentativas_carteirinha` | tentativas erradas na consulta pública |
| `private.batimento` | data da última chamada de `manter_ativo` |
| `backup.*` | cópia para restauração |
| `antes_restauracao.*` | estado anterior à última restauração |

Cadastro sem CPF recebe um código provisório (`PENDENTE-0000`, com o número do cadastro)
e o alerta "Atualizar CPF", retirado quando um CPF real é informado.

## Quem acessa o quê

- **Administrador:** precisa de perfil ativo, papel `admin` e verificação em duas etapas.
- **Papel `usuario`:** existe, mas hoje não acessa os dados do cadastro.
- **Sem login:** não lê tabelas. Só chama `carteirinha`, `carteirinha_por_codigo`, `manter_ativo` e as funções da mesa
  (`mesa_entrar`, `mesa_sair`, `mesa_buscar`, `mesa_ficha`, `mesa_salvar_reservas`, `mesa_entregar`).
  As da mesa, exceto `mesa_entrar` e `mesa_sair`, exigem um código de sessão válido.

### Liberar um usuário

Crie o login em **Authentication > Users** e rode, trocando o e-mail:

```sql
update public.perfis set papel = 'admin', ativo = true where email = 'pessoa@exemplo.com';
```

Para bloquear, use `ativo = false`.

## Backup e restauração

- Cobre `beneficiarios`, `reservas`, `entrevistas` e `entregas`. Não cobre usuários, histórico nem mesa.
- **Não se atualiza sozinho.** `restaurar_backup` volta o cadastro à data do backup, informada por `info_backup`.
- Antes de sobrescrever, o estado atual é copiado para `antes_restauracao`.
- Fica no mesmo projeto: não protege contra a exclusão ou perda do projeto.

## Consultar o histórico

```sql
select quando, usuario, tabela, acao, registro, dados
from private.historico
order by quando desc
limit 50;
```

## Configurado fora do SQL (conferir no painel)

- Authentication: cadastro livre de novos usuários desativado.
- Authentication: verificação em duas etapas por aplicativo (TOTP) ativada.
- Opção de RLS automático do projeto, que cria a função `rls_auto_enable` (não incluída nestes arquivos).

## Pausa por inatividade

`06_manter_ativo.sql` cria apenas a função. Para evitar a pausa do plano gratuito, algo externo
precisa chamá-la periodicamente (por exemplo, um agendamento no GitHub Actions).
