# Cadastro da Pastoral Social

Sistema de cadastro da Pastoral Social da Paróquia São Bento do Morumbi. **Em desenvolvimento.**

## Funcionalidades

- Cadastro e consulta de beneficiários, enfermos, vulneráveis e voluntários
- Busca e filtros por status, região, tipo e alerta
- Controle das entregas do mês
- Carteirinha do beneficiário (`carteirinhas.html`): consulta somente leitura pelo CPF, com situação do laudo (sem exibir o CID) e CPF das reservas mascarado
- Layout adaptado para celular e modo claro/escuro automático

## Tecnologia

Duas páginas (`index.html` e `carteirinhas.html`) em HTML, CSS e JavaScript, com [Supabase](https://supabase.com) para autenticação e banco de dados. Publicada pelo GitHub Pages.

## Acesso

O cadastro (`index.html`) é restrito a usuários autorizados. A carteirinha não exige login: quem informa um CPF cadastrado vê os dados daquela carteirinha. Para obter acesso, fale com um administrador da Pastoral.

Administradores precisam de verificação em duas etapas (Google Authenticator), configurada no primeiro acesso. É possível confiar no navegador por 1 dia; use essa opção somente em aparelho pessoal com bloqueio de tela.

## Privacidade

O sistema trata dados pessoais e de saúde, protegidos pela LGPD. **Nunca inclua neste repositório** planilhas, exportações, backups, senhas ou chaves secretas.
