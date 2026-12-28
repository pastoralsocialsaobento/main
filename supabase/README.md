# Banco de dados (Supabase)

Estrutura do banco, sem dados. Em um projeto novo, rode no SQL Editor nesta ordem:

| Ordem | Arquivo | Conteúdo |
|---|---|---|
| 1 | `01_cadastro.sql` | beneficiários, reservas, entrevistas, entregas e ajuste de CPF |
| 2 | `02_acesso.sql` | perfis, verificação em duas etapas e regras de acesso |
| 3 | `03_backup.sql` | tabelas de backup e restauração |
| 4 | `04_historico.sql` | histórico de alterações |
| 5 | `05_carteirinha.sql` | consulta pública por CPF |
| 6 | `06_manter_ativo.sql` | chamada contra pausa por inatividade |
| 7 | `mesa.sql` | mesa de entregas por link temporário |

## Configurado fora do SQL (conferir no painel)

- Authentication: desativar o cadastro livre de novos usuários.
- Authentication: verificação em duas etapas por aplicativo (TOTP) ativa.
- "Enable automatic RLS" do projeto (cria a função `rls_auto_enable`, que não está nestes arquivos).

## Cuidados

- Os arquivos criam o que falta e atualizam funções e regras. Não alteram colunas de tabelas que já existem.
- Nunca inclua aqui dados, e-mails de usuários, senhas ou chaves secretas.
