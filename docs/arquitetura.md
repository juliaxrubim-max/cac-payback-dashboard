# Arquitetura

```
Relatórios em planilhas (pasta central)
        |  Google Apps Script (identifica os arquivos pelo nome e unifica a estrutura)
        v
BigQuery (camada raw)  +  faturas, alocação, churn
        |  SQL (GoogleSQL), uma etapa por CTE
        v
cac_detalhe  (1 linha por cliente x fatura)
   |-> cac_visao_geral  (visão geral)
   '-> cac_financeiro  (visão financeira)
        |  Apps Script publica JSON
        v
Dashboard (HTML, CSS, JavaScript): filtros, cálculo das taxas, gráficos, mapas de calor
```

## Indicadores principais

- **Payback:** faturamento pago acumulado da safra ÷ valor investido. Ao chegar a 100%, o investimento foi recuperado.
- **Retenção e churn:** por safra de aquisição, perfil e período.
