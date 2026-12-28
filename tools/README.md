# Ferramentas

Ferramentas de apoio do Cadastro da Pastoral Social. Esta pasta fica no repositório, mas **não é publicada** no GitHub Pages.

## `carteirinhas.html`: carteirinha por CPF

Consulta somente leitura da carteirinha do beneficiário pelo CPF, sem login. Mostra número, nome, tipo, status, situação do laudo, reservas e entregas dos últimos 12 meses.

A função do banco que a página usa está em `supabase/05_carteirinha.sql`.

### Habilitar e desabilitar

Essa funcionalidade **vem desabilitada por padrão**. Ela é habilitada ou desabilitada no SQL Editor do Supabase:

```sql
-- Desabilitar carteirinhas.html
revoke execute on function public.carteirinha(text) from anon, authenticated;

-- Habilitar carteirinhas.html
grant execute on function public.carteirinha(text) to anon, authenticated;
```

Rode somente o comando desejado. Depois de usar, desabilite novamente.

### Prevenções

A página conta com prevenções contra *enumeration*, *web scraping*, *data mining* e *data harvesting*:

- **Bloqueio por tentativas:** após poucos CPFs errados, o mesmo endereço de rede fica temporariamente impedido de consultar.
- **Controle no banco de dados:** o bloqueio é feito no servidor, e não pode ser desligado alterando a página.
- **Sem acesso direto às tabelas:** visitantes sem login só podem usar a função de consulta, que recebe um CPF por vez e não lista beneficiários.
- **Dados reduzidos:** o código CID não é enviado (apenas a situação do laudo), e o CPF das reservas é mascarado.
- **Somente leitura:** a carteirinha não altera cadastros.

### Limitações

- Essas medidas dificultam a coleta de dados, mas não a tornam impossível: quem trocar de endereço de rede pode fazer novas tentativas, e quem já souber o CPF de um beneficiário consegue ver a carteirinha dele.
- Não publicar a página **não desativa a consulta no banco**: enquanto a função existir e estiver liberada para visitantes, ela pode ser chamada de fora do site.
