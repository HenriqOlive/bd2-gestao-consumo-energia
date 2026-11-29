-- =====================================================
-- 06_dml_fatura.sql — DML: faturas mensais (maio a outubro = 300 faturas)
-- Executar DEPOIS do 05. Nada é digitado à mão: tudo é calculado a partir do consumo.
-- =====================================================
USE consumo_energia;

-- Uma fatura por unidade por mês (maio a outubro de 2026).
--  total_kwh   = soma do consumo diário do mês
--  id_tarifa   = tarifa vigente no mês, para a zona e o tipo de imóvel da unidade
--  valor_total = total_kwh x valor_kwh
--  emissão     = dia 5 do mês seguinte; vencimento = emissão + 25 dias
--  status      = maio a agosto PAGA; setembro: unidades múltiplas de 7 ATRASADA; outubro: múltiplas de 3 ABERTA
INSERT INTO fatura (id_unidade_consumo, id_tarifa, mes_referencia, total_kwh, valor_total,
                    data_emissao, data_vencimento, status_pagamento)
SELECT s.id_unidade_consumo,
       t.id_tarifa,
       s.mes,
       s.total,
       ROUND(s.total * t.valor_kwh, 2),
       DATE_ADD(DATE_ADD(s.mes, INTERVAL 1 MONTH), INTERVAL 4 DAY),
       DATE_ADD(DATE_ADD(s.mes, INTERVAL 1 MONTH), INTERVAL 29 DAY),
       CASE WHEN s.mes = '2026-09-01' AND MOD(s.id_unidade_consumo, 7) = 0 THEN 'ATRASADA'
            WHEN s.mes = '2026-10-01' AND MOD(s.id_unidade_consumo, 3) = 0 THEN 'ABERTA'
            ELSE 'PAGA' END
FROM (SELECT id_unidade_consumo,
             DATE_SUB(data, INTERVAL DAYOFMONTH(data) - 1 DAY) AS mes,
             SUM(total_kwh) AS total
      FROM consumo
      WHERE data < '2026-11-01'
      GROUP BY id_unidade_consumo, DATE_SUB(data, INTERVAL DAYOFMONTH(data) - 1 DAY)) s
JOIN unidade_consumo u ON u.id_unidade_consumo = s.id_unidade_consumo
JOIN tarifa t ON t.id_zona = u.id_zona
             AND t.id_tipo_imovel = u.id_tipo_imovel
             AND t.data_inicio_vigencia <= s.mes
             AND (t.data_fim_vigencia IS NULL OR t.data_fim_vigencia >= s.mes)
ORDER BY s.mes, s.id_unidade_consumo;

-- Fechamento do mês: liga cada dia de maio a outubro à fatura da sua unidade e mês.
-- Os dias de novembro (01 a 22) continuam com id_fatura NULL (ainda não faturados).
UPDATE consumo c
JOIN fatura f ON f.id_unidade_consumo = c.id_unidade_consumo
             AND c.data BETWEEN f.mes_referencia AND LAST_DAY(f.mes_referencia)
SET c.id_fatura = f.id_fatura
WHERE c.id_fatura IS NULL;

-- Conferência (resultado esperado ao lado):
SELECT 'consumo' AS item, COUNT(*) AS valor FROM consumo                                  -- 10300
UNION ALL SELECT 'consumo sem fatura', COUNT(*) FROM consumo WHERE id_fatura IS NULL      -- 1100
UNION ALL SELECT 'fatura', COUNT(*) FROM fatura                                           -- 300
UNION ALL SELECT 'meta_consumo', COUNT(*) FROM meta_consumo                               -- 300
UNION ALL SELECT 'unidade_consumo', COUNT(*) FROM unidade_consumo                         -- 50
UNION ALL SELECT 'faturas inconsistentes', COUNT(*) FROM fatura f                         -- 0
  WHERE ABS(f.total_kwh - (SELECT SUM(c.total_kwh) FROM consumo c WHERE c.id_fatura = f.id_fatura)) > 0.001;
