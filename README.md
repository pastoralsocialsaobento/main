# Cadastro da Pastoral Social

Sistema de cadastro da Pastoral Social da Paróquia São Bento do Morumbi. **Em desenvolvimento.**

## Funcionalidades

- Cadastro e consulta de beneficiários, enfermos, vulneráveis e voluntários
- Busca e filtros por status, região, tipo e alerta
- Ficha com reservas, entregas e entrevista social; CPF ausente gera o alerta "Atualizar CPF"
- Controle das entregas do mês
- Histórico de alterações, consultado pelo painel do Supabase
- Restauração do backup pelo cadastro (somente administradores)
- Carteirinha do beneficiário (`carteirinhas.html`): consulta somente leitura pelo CPF, com situação do laudo (sem exibir o CID) e CPF das reservas mascarado
- Carteirinha por link fixo (`carteirinha.html`): abre direto pelo QR code de cada beneficiário, sem digitar CPF
- Mesa de entregas (`mesa.html`): busca por número, CPF, nome ou reserva; edita somente as reservas e registra a cesta do mês, que é bloqueada para cadastro inativo ou com alerta
- Layout adaptado para celular e modo claro/escuro automático

## Tecnologia

Três páginas (`index.html`, `carteirinhas.html` e `mesa.html`, com os estilos em `estilos.css`) em HTML, CSS e JavaScript, com [Supabase](https://supabase.com) para autenticação e banco de dados. Publicada pelo GitHub Pages.

## Acesso

O cadastro (`index.html`) é restrito a administradores. A carteirinha não exige login: quem informa um CPF cadastrado vê os dados daquela carteirinha. Para obter acesso, fale com um administrador da Pastoral.

Administradores precisam de verificação em duas etapas (Google Authenticator), configurada no primeiro acesso. É possível confiar no navegador por 1 dia; use essa opção somente em aparelho pessoal com bloqueio de tela.

### Mesa de entregas

A `mesa.html` não tem login. Um administrador gera, na aba **Mesa** do cadastro, um link (ou código QR) por voluntário. O link vale uma única vez, o acesso vence em poucas horas e pode ser encerrado a qualquer momento. As funções do banco estão em `supabase/07_mesa.sql`.

Quem estiver com o aparelho ou receber um link antes do voluntário consegue usar o acesso. O nome no link é o informado pelo administrador, não uma identidade comprovada.

## Banco de dados

A estrutura do banco está na pasta [`supabase/`](supabase/), em arquivos numerados de `01` a `08`, sem dados. Em um projeto novo, rode-os em ordem no SQL Editor do Supabase antes de publicar as páginas. O [README da pasta](supabase/README.md) detalha tabelas, acessos, backup e configurações do painel.

O backup fica no mesmo projeto e não se atualiza sozinho: restaurá-lo desfaz o que foi alterado depois da data da cópia.

## Prevenções contra *enumeration*, *web scraping*, *data mining* e *data harvesting*:

- **Bloqueio por tentativas:** após poucos CPFs errados, o mesmo endereço
  de rede fica temporariamente impedido de consultar.
- **Controle no banco de dados:** o bloqueio é feito no servidor, e não
  pode ser desligado alterando a página.
- **Sem acesso direto às tabelas:** visitantes sem login só podem usar a
  função de consulta, que recebe um CPF por vez e não lista beneficiários.
- **Dados reduzidos:** o código CID não é enviado (apenas a situação do
  laudo), e o CPF das reservas é mascarado.
- **Somente leitura:** a carteirinha não altera cadastros.

### Limitações

Essas medidas dificultam coletas de dados do tipo *enumeration*, *web scraping*,
*data mining* e *data harvesting*, mas não a tornam impossível:
quem trocar de endereço de rede pode fazer novas tentativas, e quem já
souber o CPF de um beneficiário consegue ver sua respectiva carteirinha.

## Privacidade

O sistema trata dados pessoais e de saúde, protegidos pela LGPD. **Nunca inclua neste repositório** planilhas, exportações, backups, senhas ou chaves secretas.
