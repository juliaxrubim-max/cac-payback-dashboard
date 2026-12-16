-- =====================================================================
-- EXEMPLO ILUSTRATIVO | Etapa 2: tabela de detalhe (uma linha por cliente x fatura)
-- Nomes fictícios e regras simplificadas. A versão real concentrava as
-- regras de negócio nesta tabela; aqui ficam só as ideias principais.
--
-- Por que existe: todas as visões do painel partem desta tabela, então
-- uma regra muda em um lugar só.
-- =====================================================================
CREATE OR REPLACE TABLE `my-project.analytics.cac_detalhe` AS

WITH faturas AS (
  SELECT
    id_cliente,
    parceiro,
    DATE_TRUNC(mes_referencia, MONTH) AS mes_referencia,
    status_pagamento,
    data_vencimento,
    data_liquidacao,
    valor_emitido,
    valor_pago
  FROM `my-project.raw.faturas`
),

base AS (
  -- clientes sem fatura continuam na base (uma linha com a fatura vazia)
  SELECT c.*, f.* EXCEPT (id_cliente, parceiro),
         (f.mes_referencia > c.mes_entrada
          AND IFNULL(f.valor_emitido, 0) > 0
          AND IFNULL(f.status_pagamento, '') NOT IN ('cancelada', 'informativa')) AS fatura_valida
  FROM `my-project.analytics.clientes_padronizados` c
  LEFT JOIN faturas f USING (id_cliente, parceiro)
),

ordenada AS (
  -- ordem das faturas válidas: a primeira identifica a "ativação"
  SELECT b.*,
         IF(b.fatura_valida,
            ROW_NUMBER() OVER (
              PARTITION BY b.id_cliente, b.parceiro, b.fatura_valida
              ORDER BY b.mes_referencia),
            NULL) AS ordem_fatura_valida
  FROM base b
)

SELECT
  parceiro,
  id_cliente,
  FORMAT_DATE('%Y-%m', mes_entrada)                           AS mes_entrada,
  FORMAT_DATE('%Y-%m', mes_referencia)                        AS mes_referencia,
  DATE_DIFF(mes_referencia, mes_entrada, MONTH)               AS meses_desde_entrada,
  valor_investido,
  valor_emitido,
  valor_pago,

  -- situação da fatura (grupos exclusivos)
  CASE
    WHEN NOT IFNULL(fatura_valida, FALSE)                     THEN NULL
    WHEN data_liquidacao IS NOT NULL                          THEN 'Paga'
    WHEN data_churn IS NOT NULL                               THEN 'Cliente cancelado'
    WHEN data_vencimento >= CURRENT_DATE()                    THEN 'A vencer'
    ELSE 'Vencida'
  END                                                         AS situacao_fatura,

  -- indicadores 0/1: as agregações só precisam somá-los
  IF(data_churn IS NOT NULL, 1, 0)                            AS flag_churn,
  IF(IFNULL(fatura_valida, FALSE), 1, 0)                      AS flag_fatura_valida,
  IF(ordem_fatura_valida = 1, 1, 0)                           AS flag_primeira_fatura,
  IF(IFNULL(data_vencimento < CURRENT_DATE(), FALSE)
     AND data_liquidacao IS NULL, 1, 0)                       AS flag_nao_paga
FROM ordenada;
