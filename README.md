# Cadastro da Pastoral Social

Sistema de cadastro da Pastoral Social da Paróquia São Bento do Morumbi. **Em desenvolvimento.**

## Funcionalidades

- Cadastro e consulta de beneficiários, enfermos, vulneráveis e voluntários
- Busca e filtros por status, região, tipo e alerta
- Ficha com reservas, entregas e entrevista social; CPF ausente gera o alerta "Atualizar CPF"
- Controle das entregas mês a mês, de mar/26 a fev/27
- Histórico de alterações, consultado pelo painel do Supabase
- Restauração do backup pelo cadastro (somente administradores)
- Carteirinha por link fixo (`carteirinha.html`): abre direto pelo QR code de cada beneficiário, sem digitar CPF
- Mesa de entregas (`mesa.html`): busca por número, CPF, nome ou reserva; edita somente as reservas e registra a cesta do mês, que é bloqueada para cadastro inativo ou com alerta
- Layout adaptado para celular e modo claro/escuro automático

## Tecnologia

Três páginas publicadas (`index.html`, `carteirinha.html` e `mesa.html`, com os estilos em `estilos.css`) em HTML, CSS e JavaScript, com [Supabase](https://supabase.com) para autenticação e banco de dados. Publicada pelo GitHub Pages. As pastas `supabase/` e `tools/` ficam no repositório, mas não são publicadas no site (`_config.yml`).

## Acesso

O cadastro (`index.html`) é restrito a administradores. A carteirinha (`carteirinha.html`) não exige login: quem tiver o link ou o QR code de um beneficiário vê os dados daquela carteirinha. Para obter acesso, fale com um administrador da Pastoral.

Administradores precisam de verificação em duas etapas (Google Authenticator), configurada no primeiro acesso. É possível confiar no navegador por 1 dia; use essa opção somente em aparelho pessoal com bloqueio de tela.

### Mesa de entregas

A `mesa.html` não tem login. Um administrador gera, na aba **Mesa** do cadastro, um link (ou código QR) por voluntário. O link vale uma única vez, o acesso vence em poucas horas e pode ser encerrado a qualquer momento. As funções do banco estão em `supabase/07_mesa.sql`.

Quem estiver com o aparelho ou receber um link antes do voluntário consegue usar o acesso. O nome no link é o informado pelo administrador, não uma identidade comprovada.

## Ferramentas

A consulta de carteirinha por CPF está em [`tools/`](tools/) e não é publicada no site. Veja o [README da pasta](tools/README.md).

## Banco de dados

A estrutura do banco está na pasta [`supabase/`](supabase/), em arquivos numerados de `01` a `08`, sem dados. Em um projeto novo, rode-os em ordem no SQL Editor do Supabase antes de publicar as páginas. O [README da pasta](supabase/README.md) detalha tabelas, acessos, backup e configurações do painel.

O backup fica no mesmo projeto e não se atualiza sozinho: restaurá-lo desfaz o que foi alterado depois da data da cópia.

## Privacidade

O sistema trata dados pessoais e de saúde, protegidos pela LGPD. **Nunca inclua neste repositório** planilhas, exportações, backups, senhas ou chaves secretas.
