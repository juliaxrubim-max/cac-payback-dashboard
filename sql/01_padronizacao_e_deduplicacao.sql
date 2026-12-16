-- =====================================================================
-- EXEMPLO ILUSTRATIVO | Etapa 1: padronização e deduplicação
-- Nomes de tabelas e colunas são fictícios. Não é a consulta original:
-- mostra a linha de raciocínio, sem as regras de negócio do projeto.
--
-- Problema: relatórios de origens diferentes traziam o identificador do
-- cliente em formatos diferentes (zeros à esquerda, notação científica,
-- pontuação) e datas e números em formatos brasileiros e internacionais.
-- =====================================================================
WITH relatorio_texto AS (
  -- 1. Extração: tudo entra como texto e só é convertido depois
  SELECT
    TRIM(CAST(id_cliente AS STRING))     AS id_cliente,
    LOWER(TRIM(CAST(parceiro AS STRING))) AS parceiro,
    TRIM(CAST(mes_entrada AS STRING))    AS mes_entrada,
    TRIM(CAST(valor_investido AS STRING)) AS valor_investido
  FROM `my-project.raw.relatorio_parceiros`
  WHERE NULLIF(TRIM(CAST(arquivo AS STRING)), '') IS NOT NULL  -- ignora linhas vazias da planilha
),

relatorio_padronizado AS (
  -- 2. Padronização
  SELECT
    parceiro,
    -- identificador: resolve notação científica, ".0" no final, pontuação e zeros à esquerda
    REGEXP_REPLACE(REGEXP_REPLACE(
      IF(REGEXP_CONTAINS(id_cliente, r'[eE]'),
         CAST(SAFE_CAST(SAFE_CAST(REPLACE(id_cliente, ',', '.') AS FLOAT64) AS INT64) AS STRING),
         REGEXP_REPLACE(id_cliente, r'\.0+$', '')),
      r'[^0-9]', ''), r'^0+', '') AS id_cliente,
    -- datas: aceita dd/mm/aaaa e aaaa-mm-dd; datas inválidas viram NULL
    DATE_TRUNC(COALESCE(SAFE.PARSE_DATE('%d/%m/%Y', mes_entrada),
                        SAFE_CAST(mes_entrada AS DATE)), MONTH) AS mes_entrada,
    -- números: "1.234,56" (BR) e "1234.56" (internacional)
    SAFE_CAST(IF(STRPOS(valor_investido, ',') > 0,
                 REPLACE(REPLACE(valor_investido, '.', ''), ',', '.'),
                 valor_investido) AS FLOAT64) AS valor_investido
  FROM relatorio_texto
),

clientes AS (
  -- 3. Deduplicação: uma linha por cliente e parceiro (a entrada mais recente)
  SELECT *
  FROM relatorio_padronizado
  WHERE id_cliente != ''
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY id_cliente, parceiro
    ORDER BY mes_entrada DESC
  ) = 1
),

cancelamentos AS (
  -- 4. Regra temporal: um cancelamento de ciclo anterior não pode ser
  --    associado à entrada atual. Só vale o churn a partir do mês de entrada.
  SELECT
    c.id_cliente,
    c.parceiro,
    MIN(ch.data_cancelamento) AS data_churn
  FROM clientes c
  JOIN `my-project.raw.cancelamentos` ch
    ON ch.id_cliente = c.id_cliente
   AND DATE_TRUNC(ch.data_cancelamento, MONTH) >= c.mes_entrada
  GROUP BY 1, 2
)

SELECT c.*, k.data_churn
FROM clientes c
LEFT JOIN cancelamentos k USING (id_cliente, parceiro);
