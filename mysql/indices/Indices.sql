-- =====================================================
-- 12_indices.sql — 5 índices criados pelo grupo, com justificativa e análise EXPLAIN
-- Executar DEPOIS dos scripts 01 a 07. NÃO altera nenhum dado: só ADICIONA índices.
-- Rodar UMA vez (rodar de novo dá erro de índice duplicado). Para desfazer, use o bloco do final.
-- Para cada índice: EXPLAIN antes -> CREATE INDEX -> EXPLAIN depois.
-- Como ler o EXPLAIN: coluna "type" (ALL = lê a tabela inteira; range/ref = usa índice),
--                     "key" (índice usado) e "rows" (quantas linhas o banco estima ler).
-- Os índices das chaves estrangeiras e dos UNIQUE já existem (criados pelo banco) e não contam aqui.
-- =====================================================
USE consumo_energia;

-- -----------------------------------------------------
-- Colunas candidatas à indexação (analisadas):
--   consumo.data ............... CRIAR  (filtros por período em todas as unidades; tabela que mais cresce)
--   fatura.status_pagamento .... CRIAR  (cobrança: faturas abertas e atrasadas)
--   fatura.mes_referencia ...... CRIAR  (relatório de faturamento por mês)
--   meta_consumo.data_referente  CRIAR  (metas de um mês, usadas na comparação meta x realizado)
--   tarifa (zona, tipo, vigência) CRIAR (descobrir a tarifa vigente)
--   consumo.total_kwh .......... NÃO CRIAR (ajudaria a achar picos, mas cada índice a mais deixa
--                                           a inclusão de consumo mais lenta na tabela que mais cresce)
--   clientes.nome .............. NÃO CRIAR (tabela pequena; o ganho só aparece em volume bem maior)
-- -----------------------------------------------------

-- =====================================================
-- I1 | consumo(data)
-- Por quê: o UNIQUE (id_unidade_consumo, data) só ajuda quando a consulta começa pela unidade.
--          Consultas só por período (fechamento do mês, Q4) precisavam varrer tudo.
-- Consulta beneficiada: consumo do mês de outubro, somado por unidade.
-- =====================================================
EXPLAIN SELECT id_unidade_consumo, SUM(total_kwh)
        FROM consumo
        WHERE data BETWEEN '2026-10-01' AND '2026-10-31'
        GROUP BY id_unidade_consumo;

CREATE INDEX idx_consumo_data ON consumo (data);

EXPLAIN SELECT id_unidade_consumo, SUM(total_kwh)
        FROM consumo
        WHERE data BETWEEN '2026-10-01' AND '2026-10-31'
        GROUP BY id_unidade_consumo;

-- =====================================================
-- I2 | fatura(status_pagamento, data_vencimento)
-- Por quê: a cobrança consulta sempre as faturas ABERTA/ATRASADA, ordenadas pelo vencimento.
--          Só uma pequena parte das faturas está pendente.
-- Consulta beneficiada: Q8 e a view v_faturas_pendentes.
-- =====================================================
EXPLAIN SELECT id_fatura, id_unidade_consumo, valor_total, data_vencimento
        FROM fatura
        WHERE status_pagamento IN ('ABERTA', 'ATRASADA')
        ORDER BY data_vencimento;

CREATE INDEX idx_fatura_status_venc ON fatura (status_pagamento, data_vencimento);

EXPLAIN SELECT id_fatura, id_unidade_consumo, valor_total, data_vencimento
        FROM fatura
        WHERE status_pagamento IN ('ABERTA', 'ATRASADA')
        ORDER BY data_vencimento;

-- =====================================================
-- I3 | fatura(mes_referencia)
-- Por quê: o UNIQUE (id_unidade_consumo, mes_referencia) só serve quando se começa pela unidade;
--          o relatório de faturamento de um mês, para todas as unidades, não o aproveita.
-- Consulta beneficiada: faturas emitidas para outubro/2026.
-- =====================================================
EXPLAIN SELECT * FROM fatura WHERE mes_referencia = '2026-10-01';

CREATE INDEX idx_fatura_mes ON fatura (mes_referencia);

EXPLAIN SELECT * FROM fatura WHERE mes_referencia = '2026-10-01';

-- =====================================================
-- I4 | meta_consumo(data_referente)
-- Por quê: na comparação meta x realizado (Q4) se buscam as metas de um mês de todas as unidades;
--          o UNIQUE (id_unidade_consumo, data_referente) começa pela unidade e não ajuda aqui.
-- Consulta beneficiada: metas de outubro/2026.
-- =====================================================
EXPLAIN SELECT * FROM meta_consumo WHERE data_referente = '2026-10-01';

CREATE INDEX idx_meta_data ON meta_consumo (data_referente);

EXPLAIN SELECT * FROM meta_consumo WHERE data_referente = '2026-10-01';

-- =====================================================
-- I5 | tarifa(id_zona, id_tipo_imovel, data_inicio_vigencia)
-- Por quê: achar a tarifa vigente de uma zona e tipo de imóvel é a busca mais repetida do sistema
--          (Q1, fechamento do mês, RF20). O índice composto atende zona, tipo e data de uma vez,
--          em vez de juntar dois índices separados.
-- Consulta beneficiada: tarifa vigente em 01/10/2026 da zona Norte (3), residencial (1).
-- =====================================================
EXPLAIN SELECT valor_kwh
        FROM tarifa
        WHERE id_zona = 3 AND id_tipo_imovel = 1
          AND data_inicio_vigencia <= '2026-10-01'
          AND (data_fim_vigencia IS NULL OR data_fim_vigencia >= '2026-10-01');

CREATE INDEX idx_tarifa_vigencia ON tarifa (id_zona, id_tipo_imovel, data_inicio_vigencia);

EXPLAIN SELECT valor_kwh
        FROM tarifa
        WHERE id_zona = 3 AND id_tipo_imovel = 1
          AND data_inicio_vigencia <= '2026-10-01'
          AND (data_fim_vigencia IS NULL OR data_fim_vigencia >= '2026-10-01');

-- =====================================================
-- Conferência: os 5 índices criados (esperado: 5 linhas)
-- =====================================================
SELECT table_name, index_name, GROUP_CONCAT(column_name ORDER BY seq_in_index) AS colunas
FROM information_schema.statistics
WHERE table_schema = 'consumo_energia'
  AND index_name IN ('idx_consumo_data', 'idx_fatura_status_venc', 'idx_fatura_mes',
                     'idx_meta_data', 'idx_tarifa_vigencia')
GROUP BY table_name, index_name
ORDER BY table_name, index_name;

-- =====================================================
-- PARA DESFAZER (remove os 5 índices; os dados não são afetados).
-- Tire os "-- " do começo das linhas e execute.
-- =====================================================
-- DROP INDEX idx_consumo_data ON consumo;
-- DROP INDEX idx_fatura_status_venc ON fatura;
-- DROP INDEX idx_fatura_mes ON fatura;
-- DROP INDEX idx_meta_data ON meta_consumo;
-- DROP INDEX idx_tarifa_vigencia ON tarifa;
