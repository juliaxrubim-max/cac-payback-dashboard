-- =====================================================================
-- EXEMPLO ILUSTRATIVO | Etapa 3: tabelas agregadas para o dashboard
-- Nomes fictícios. O dashboard carregava os dados por planilhas
-- intermediárias, e a tabela de detalhe era pesada demais. A solução foram
-- duas tabelas agregadas, uma para cada visão do painel.
--
-- Regra de ouro: NÃO guardar percentuais. Guardar numerador e denominador
-- e dividir depois dos filtros, para não calcular média de percentuais.
-- =====================================================================

-- ---------------------------------------------------------------------
-- A) Visão geral da carteira (primeira cobrança)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TABLE `my-project.analytics.cac_visao_geral` AS
WITH uma_linha_por_cliente AS (
  -- na tabela de detalhe o cliente se repete a cada fatura: reduz antes de contar
  SELECT
    parceiro, canal, id_cliente, mes_entrada,
    ANY_VALUE(valor_investido)             AS valor_investido,
    MAX(flag_churn)                        AS flag_churn,
    MAX(flag_primeira_fatura)              AS flag_ativado,
    MAX(IF(flag_primeira_fatura = 1, flag_nao_paga, 0)) AS flag_primeira_nao_paga
  FROM `my-project.analytics.cac_detalhe`
  GROUP BY parceiro, canal, id_cliente, mes_entrada
)
SELECT
  mes_entrada, parceiro, canal,
  COUNT(*)                               AS clientes,            -- denominador
  SUM(flag_ativado)                      AS clientes_ativados,   -- numerador
  SUM(flag_churn)                        AS clientes_churn,
  SUM(flag_primeira_nao_paga)            AS primeiras_faturas_nao_pagas,
  ROUND(SUM(IFNULL(valor_investido, 0)), 2) AS valor_investido
FROM uma_linha_por_cliente
GROUP BY mes_entrada, parceiro, canal;

-- ---------------------------------------------------------------------
-- B) Visão financeira, com dois tipos de linha
--    'cliente': o investimento entra UMA vez por cliente
--    'fatura' : faturamento por safra x mês da fatura
-- Assim o investimento inicial não é somado de novo a cada fatura.
-- ---------------------------------------------------------------------
CREATE OR REPLACE TABLE `my-project.analytics.cac_financeiro` AS
SELECT 'cliente' AS tipo_linha, mes_entrada, CAST(NULL AS INT64) AS meses_desde_entrada,
       parceiro, canal,
       SUM(valor_investido) AS valor_investido,
       CAST(NULL AS FLOAT64) AS valor_pago
FROM (
  SELECT parceiro, canal, id_cliente, mes_entrada, ANY_VALUE(valor_investido) AS valor_investido
  FROM `my-project.analytics.cac_detalhe`
  GROUP BY 1, 2, 3, 4
)
GROUP BY mes_entrada, parceiro, canal

UNION ALL

SELECT 'fatura', mes_entrada, meses_desde_entrada, parceiro, canal,
       CAST(NULL AS FLOAT64),
       SUM(IF(situacao_fatura = 'Paga', valor_pago, 0))
FROM `my-project.analytics.cac_detalhe`
WHERE flag_fatura_valida = 1
GROUP BY mes_entrada, meses_desde_entrada, parceiro, canal;

-- Payback no dashboard (por safra):
--   faturamento pago acumulado até o mês k  ÷  valor investido da safra
--   ao chegar a 100%, o investimento foi recuperado.
