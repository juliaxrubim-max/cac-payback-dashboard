# Painel de retorno do investimento em aquisição de clientes (CAC)

**Ferramentas:** ![SQL](https://img.shields.io/badge/SQL-336791?style=flat&logo=postgresql&logoColor=white) ![BigQuery](https://img.shields.io/badge/BigQuery-4285F4?style=flat&logo=googlebigquery&logoColor=white) ![Apps Script](https://img.shields.io/badge/Apps%20Script-4285F4?style=flat&logo=google&logoColor=white) ![HTML/JavaScript](https://img.shields.io/badge/HTML%2FJavaScript-F7DF1E?style=flat&logo=javascript&logoColor=white)

Versão pública e **mascarada** de um projeto real de analytics: um dashboard que mostra se o investimento em aquisição de clientes se paga, em quanto tempo e com que risco.

> As consultas deste repositório são **exemplos ilustrativos**, com nomes fictícios e regras simplificadas. Elas mostram a abordagem e as técnicas que usei, e não reproduzem as consultas, os dados nem as regras comerciais de nenhuma empresa.

## O problema

Parceiros investiam na aquisição de novos clientes e perguntavam se o retorno compensava. O acompanhamento era feito em mais de dez planilhas com estruturas diferentes e só olhava a primeira cobrança.

## A solução

1. Consolidação automática dos relatórios em uma pasta central (Google Apps Script) e carga no BigQuery.
2. Modelagem em **3 tabelas**, com uma única fonte das regras de negócio:

| Tabela | Grão | Para que serve |
|---|---|---|
| `cac_detalhe` | 1 linha por cliente x fatura | Concentra as regras de negócio em um só lugar |
| `cac_visao_geral` | mês de entrada x parceiro x canal | Visão geral da carteira e da primeira cobrança |
| `cac_financeiro` | 2 tipos de linha: cliente e fatura | Visão financeira: retorno e payback por safra |

3. Dashboard em HTML, CSS e JavaScript consumindo os dados em JSON.

## Decisões técnicas

- **Três tabelas em vez de uma:** a tabela detalhada com todo o histórico deixava o carregamento pesado. As agregadas reduzem o volume sem perder capacidade analítica.
- **Numeradores e denominadores, não percentuais:** as taxas são recalculadas depois dos filtros, evitando média de percentuais.
- **Dois tipos de linha na tabela financeira:** o investimento inicial de um cliente não é contado de novo a cada fatura.
- **Regra temporal de churn:** um cancelamento de ciclo anterior não é associado à entrada atual.

## Técnicas de SQL (BigQuery / GoogleSQL)

CTEs por etapa (extração, padronização, deduplicação, enriquecimento, regras e consolidação), `ROW_NUMBER` + `QUALIFY`, `COUNT OVER`, `SAFE_CAST`, `SAFE.PARSE_DATE`, `REGEXP_REPLACE`, `NORMALIZE`, `DATE_TRUNC`, `DATE_DIFF`, `STRING_AGG`, `ANY_VALUE`, agregações condicionais e `UNION ALL`.

## Estrutura

```
sql/
  01_padronizacao_e_deduplicacao.sql  # regex, datas e números, QUALIFY, regra temporal de churn
  02_tabela_de_detalhe.sql            # uma linha por cliente x fatura, com flags 0/1
  03_tabelas_agregadas.sql            # numerador e denominador, dois tipos de linha
dashboard/
  painel-cac-exemplo.html             # dashboard de exemplo com dados fictícios
docs/
  arquitetura.md
```

## Uso de IA

Usei IA generativa como apoio (entender a planilha original, prototipar a parte visual e documentar as consultas). A definição das regras, a validação dos cálculos e a revisão da documentação foram minhas.

## Limitações desta versão

- As consultas não rodam sem as tabelas de origem (nomes fictícios como `my-project.raw.*`).
- Regras comerciais e contratuais do projeto original não estão aqui.
- O dashboard de exemplo usa dados gerados aleatoriamente.
