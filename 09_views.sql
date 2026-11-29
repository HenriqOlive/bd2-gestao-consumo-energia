-- =====================================================
-- 09_views.sql — 5 views do banco consumo_energia
-- Executar DEPOIS dos scripts 01 a 07. Pode rodar mais de uma vez (CREATE OR REPLACE).
-- Uma view é uma consulta salva com nome: quem usa filtra depois, sem repetir o SQL.
-- Nenhuma delas mostra CPF, CNPJ, e-mail ou telefone.
-- =====================================================
USE consumo_energia;

-- -----------------------------------------------------
-- V1 | Cobrança: faturas em aberto ou atrasadas, com o cliente e os dias de atraso
-- -----------------------------------------------------
CREATE OR REPLACE VIEW v_faturas_pendentes AS
SELECT f.id_fatura,
       cl.id_cliente,
       COALESCE(cl.nome, cl.razao_social)  AS cliente,
       f.id_unidade_consumo,
       f.mes_referencia,
       f.total_kwh,
       f.valor_total,
       f.data_vencimento,
       f.status_pagamento,
       CASE WHEN f.status_pagamento = 'ATRASADA'
            THEN DATEDIFF(CURDATE(), f.data_vencimento) END AS dias_em_atraso
FROM fatura f
JOIN unidade_consumo u ON u.id_unidade_consumo = f.id_unidade_consumo
JOIN clientes cl       ON cl.id_cliente = u.id_cliente
WHERE f.status_pagamento IN ('ABERTA', 'ATRASADA');

-- Exemplo: as 5 faturas atrasadas de maior valor
SELECT * FROM v_faturas_pendentes
WHERE status_pagamento = 'ATRASADA'
ORDER BY valor_total DESC
LIMIT 5;

-- -----------------------------------------------------
-- V2 | Manutenção: sensores que não estão ativos, com modelo, local e instalador
-- -----------------------------------------------------
CREATE OR REPLACE VIEW v_sensores_com_problema AS
SELECT s.id_sensor,
       s.numero_serie,
       st.tipo_status,
       ms.nome_modelo,
       ms.fabricante,
       s.id_unidade_consumo,
       z.nome_zona,
       e.bairro,
       fu.nome AS instalador,
       s.data_instalacao_sensor
FROM sensor s
JOIN status_sensor st  ON st.id_status = s.id_status
JOIN modelo_sensor ms  ON ms.id_modelo = s.id_modelo
JOIN funcionario fu    ON fu.id_funcionario = s.id_funcionario_instalador
JOIN unidade_consumo u ON u.id_unidade_consumo = s.id_unidade_consumo
JOIN zona_municipal z  ON z.id_zona = u.id_zona
JOIN endereco e        ON e.id_endereco = u.id_endereco
WHERE st.tipo_status <> 'Ativo';

-- Exemplo: só os sensores com defeito
SELECT * FROM v_sensores_com_problema
WHERE tipo_status = 'Defeito';

-- -----------------------------------------------------
-- V3 | Relatório: consumo de cada unidade, mês a mês (total, média, menor e maior dia)
-- -----------------------------------------------------
CREATE OR REPLACE VIEW v_consumo_mensal_unidade AS
SELECT id_unidade_consumo,
       DATE_FORMAT(data, '%Y-%m')  AS mes,
       COUNT(*)                    AS dias,
       ROUND(SUM(total_kwh), 2)    AS total_kwh,
       ROUND(AVG(total_kwh), 2)    AS media_diaria,
       MIN(total_kwh)              AS menor_dia,
       MAX(total_kwh)              AS maior_dia
FROM consumo
GROUP BY id_unidade_consumo, DATE_FORMAT(data, '%Y-%m');

-- Exemplo: histórico da unidade 21
SELECT * FROM v_consumo_mensal_unidade
WHERE id_unidade_consumo = 21
ORDER BY mes;

-- -----------------------------------------------------
-- V4 | Consolidação gerencial: clientes, unidades e consumo por zona da cidade
-- -----------------------------------------------------
CREATE OR REPLACE VIEW v_consumo_por_zona AS
SELECT z.nome_zona,
       COUNT(DISTINCT u.id_cliente)          AS clientes,
       COUNT(DISTINCT u.id_unidade_consumo)  AS unidades,
       ROUND(SUM(c.total_kwh), 2)            AS consumo_total_kwh
FROM zona_municipal z
JOIN unidade_consumo u ON u.id_zona = z.id_zona
JOIN consumo c         ON c.id_unidade_consumo = u.id_unidade_consumo
GROUP BY z.nome_zona;

-- Exemplo: zonas por consumo, da maior para a menor
SELECT * FROM v_consumo_por_zona
ORDER BY consumo_total_kwh DESC;

-- -----------------------------------------------------
-- V5 | Atendimento: uma linha por cliente, com unidades, sensores, total faturado e total em aberto
-- (simplifica uma consulta que juntaria 4 tabelas e agregaria 2 vezes)
-- -----------------------------------------------------
CREATE OR REPLACE VIEW v_resumo_cliente AS
SELECT cl.id_cliente,
       COALESCE(cl.nome, cl.razao_social)  AS cliente,
       cl.tipo_pessoa,
       COUNT(u.id_unidade_consumo)         AS unidades,
       COALESCE(SUM(s.qtd_sensores), 0)    AS sensores,
       COALESCE(SUM(f.total_faturado), 0)  AS total_faturado,
       COALESCE(SUM(f.total_em_aberto), 0) AS total_em_aberto
FROM clientes cl
LEFT JOIN unidade_consumo u ON u.id_cliente = cl.id_cliente
LEFT JOIN (SELECT id_unidade_consumo, COUNT(*) AS qtd_sensores
           FROM sensor
           GROUP BY id_unidade_consumo) s ON s.id_unidade_consumo = u.id_unidade_consumo
LEFT JOIN (SELECT id_unidade_consumo,
                  SUM(valor_total) AS total_faturado,
                  SUM(CASE WHEN status_pagamento IN ('ABERTA', 'ATRASADA')
                           THEN valor_total ELSE 0 END) AS total_em_aberto
           FROM fatura
           GROUP BY id_unidade_consumo) f ON f.id_unidade_consumo = u.id_unidade_consumo
GROUP BY cl.id_cliente, cl.nome, cl.razao_social, cl.tipo_pessoa;

-- Exemplo: os 5 clientes com mais valor em aberto
SELECT * FROM v_resumo_cliente
ORDER BY total_em_aberto DESC
LIMIT 5;
