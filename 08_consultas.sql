-- =====================================================
-- 08_consultas.sql — 12 consultas SQL (SELECT) do banco consumo_energia
-- Executar DEPOIS dos scripts 01 a 07. Cada consulta indica o requisito (RF) que atende.
-- Rodar uma por vez (selecione o trecho e use o raio com cursor).
-- =====================================================
USE consumo_energia;

-- -----------------------------------------------------
-- Q1 | RF20 | Qual é a tarifa vigente hoje, por zona e tipo de imóvel?
-- Recursos: INNER JOIN (3 tabelas), WHERE, ORDER BY
-- -----------------------------------------------------
SELECT z.nome_zona, ti.nome_tipo, t.valor_kwh, t.data_inicio_vigencia
FROM tarifa t
JOIN zona_municipal z  ON z.id_zona = t.id_zona
JOIN tipo_imovel ti    ON ti.id_tipo_imovel = t.id_tipo_imovel
WHERE t.data_inicio_vigencia <= CURDATE()
  AND (t.data_fim_vigencia IS NULL OR t.data_fim_vigencia >= CURDATE())
ORDER BY z.nome_zona, ti.nome_tipo;

-- -----------------------------------------------------
-- Q2 | RF06 e RF03 | Qual o consumo mês a mês da unidade 1 (total, média, menor e maior dia)?
-- Recursos: SUM, AVG, MIN, MAX, COUNT, GROUP BY, WHERE, ORDER BY
-- -----------------------------------------------------
SELECT DATE_FORMAT(data, '%Y-%m')   AS mes,
       COUNT(*)                     AS dias,
       ROUND(SUM(total_kwh), 2)     AS total_kwh,
       ROUND(AVG(total_kwh), 2)     AS media_diaria,
       MIN(total_kwh)               AS menor_dia,
       MAX(total_kwh)               AS maior_dia
FROM consumo
WHERE id_unidade_consumo = 1
GROUP BY DATE_FORMAT(data, '%Y-%m')
ORDER BY mes;

-- -----------------------------------------------------
-- Q3 | RF15 | Como se compara o consumo médio diário entre grupos de unidades
--        do mesmo tipo de imóvel e da mesma zona (só grupos com 2 ou mais unidades)?
-- Recursos: INNER JOIN (4 tabelas), AVG, COUNT DISTINCT, GROUP BY, HAVING, ORDER BY
-- -----------------------------------------------------
SELECT ti.nome_tipo, z.nome_zona,
       COUNT(DISTINCT u.id_unidade_consumo) AS unidades,
       ROUND(AVG(c.total_kwh), 2)           AS media_diaria_kwh
FROM consumo c
JOIN unidade_consumo u ON u.id_unidade_consumo = c.id_unidade_consumo
JOIN tipo_imovel ti    ON ti.id_tipo_imovel = u.id_tipo_imovel
JOIN zona_municipal z  ON z.id_zona = u.id_zona
GROUP BY ti.nome_tipo, z.nome_zona
HAVING COUNT(DISTINCT u.id_unidade_consumo) >= 2
ORDER BY ti.nome_tipo, media_diaria_kwh DESC;

-- -----------------------------------------------------
-- Q4 | RF07 e RF14 | Quais as 10 unidades que mais ultrapassaram a meta de outubro/2026?
-- Recursos: INNER JOIN, subconsulta na cláusula FROM, SUM, GROUP BY, ORDER BY, LIMIT
-- -----------------------------------------------------
SELECT m.id_unidade_consumo,
       COALESCE(cl.nome, cl.razao_social)                          AS cliente,
       m.valor_meta_kwh                                            AS meta_kwh,
       ROUND(r.realizado, 2)                                       AS realizado_kwh,
       ROUND(r.realizado - m.valor_meta_kwh, 2)                    AS desvio_kwh,
       ROUND((r.realizado / m.valor_meta_kwh - 1) * 100, 1)        AS desvio_percentual
FROM meta_consumo m
JOIN unidade_consumo u ON u.id_unidade_consumo = m.id_unidade_consumo
JOIN clientes cl       ON cl.id_cliente = u.id_cliente
JOIN (SELECT id_unidade_consumo, SUM(total_kwh) AS realizado
      FROM consumo
      WHERE data BETWEEN '2026-10-01' AND '2026-10-31'
      GROUP BY id_unidade_consumo) r ON r.id_unidade_consumo = m.id_unidade_consumo
WHERE m.data_referente = '2026-10-01'
ORDER BY desvio_kwh DESC
LIMIT 10;

-- -----------------------------------------------------
-- Q5 | RF17 | Quantos clientes, quantas unidades e quanto consumo há em cada zona da cidade?
-- Recursos: INNER JOIN (3 tabelas), COUNT DISTINCT, SUM, GROUP BY, ORDER BY
-- -----------------------------------------------------
SELECT z.nome_zona,
       COUNT(DISTINCT u.id_cliente)          AS clientes,
       COUNT(DISTINCT u.id_unidade_consumo)  AS unidades,
       ROUND(SUM(c.total_kwh), 2)            AS consumo_total_kwh
FROM zona_municipal z
JOIN unidade_consumo u ON u.id_zona = z.id_zona
JOIN consumo c         ON c.id_unidade_consumo = u.id_unidade_consumo
GROUP BY z.nome_zona
ORDER BY consumo_total_kwh DESC;

-- -----------------------------------------------------
-- Q6 | RF18 | Qual o maior valor de fatura de pessoa física e de pessoa jurídica?
-- Recursos: INNER JOIN (3 tabelas), MAX, AVG, COUNT, GROUP BY
-- -----------------------------------------------------
SELECT cl.tipo_pessoa,
       COUNT(*)                     AS faturas,
       MAX(f.valor_total)           AS maior_fatura,
       ROUND(AVG(f.valor_total), 2) AS media_das_faturas
FROM fatura f
JOIN unidade_consumo u ON u.id_unidade_consumo = f.id_unidade_consumo
JOIN clientes cl       ON cl.id_cliente = u.id_cliente
GROUP BY cl.tipo_pessoa;

-- -----------------------------------------------------
-- Q7 | RF19 | Qual cliente tem o maior número de sensores? (se houver empate, mostra todos)
-- Recursos: INNER JOIN (3 tabelas), COUNT, GROUP BY, HAVING com subconsulta
-- -----------------------------------------------------
SELECT cl.id_cliente,
       COALESCE(cl.nome, cl.razao_social) AS cliente,
       cl.tipo_pessoa,
       COUNT(s.id_sensor)                 AS sensores
FROM clientes cl
JOIN unidade_consumo u ON u.id_cliente = cl.id_cliente
JOIN sensor s          ON s.id_unidade_consumo = u.id_unidade_consumo
GROUP BY cl.id_cliente, cl.nome, cl.razao_social, cl.tipo_pessoa
HAVING COUNT(s.id_sensor) = (SELECT MAX(qtd)
                             FROM (SELECT COUNT(s2.id_sensor) AS qtd
                                   FROM unidade_consumo u2
                                   JOIN sensor s2 ON s2.id_unidade_consumo = u2.id_unidade_consumo
                                   GROUP BY u2.id_cliente) x)
ORDER BY cliente;

-- -----------------------------------------------------
-- Q8 | RF09 | Quais faturas estão em aberto ou atrasadas, de quem e de quanto?
-- Recursos: INNER JOIN (3 tabelas), WHERE com IN, CASE, DATEDIFF, ORDER BY
-- -----------------------------------------------------
SELECT f.id_fatura,
       COALESCE(cl.nome, cl.razao_social)         AS cliente,
       f.id_unidade_consumo                       AS unidade,
       DATE_FORMAT(f.mes_referencia, '%m/%Y')     AS mes,
       f.total_kwh,
       f.valor_total,
       f.data_vencimento,
       f.status_pagamento,
       CASE WHEN f.status_pagamento = 'ATRASADA'
            THEN DATEDIFF(CURDATE(), f.data_vencimento) END AS dias_em_atraso
FROM fatura f
JOIN unidade_consumo u ON u.id_unidade_consumo = f.id_unidade_consumo
JOIN clientes cl       ON cl.id_cliente = u.id_cliente
WHERE f.status_pagamento IN ('ABERTA', 'ATRASADA')
ORDER BY f.status_pagamento, f.data_vencimento, f.valor_total DESC;

-- -----------------------------------------------------
-- Q9 | RF10 e RF11 | Quais sensores não estão ativos, onde estão e quem os instalou?
-- Recursos: INNER JOIN (7 tabelas), WHERE, ORDER BY
-- -----------------------------------------------------
SELECT s.id_sensor, s.numero_serie, st.tipo_status,
       ms.nome_modelo, ms.fabricante,
       z.nome_zona, e.bairro,
       fu.nome AS instalador, s.data_instalacao_sensor
FROM sensor s
JOIN status_sensor st  ON st.id_status = s.id_status
JOIN modelo_sensor ms  ON ms.id_modelo = s.id_modelo
JOIN funcionario fu    ON fu.id_funcionario = s.id_funcionario_instalador
JOIN unidade_consumo u ON u.id_unidade_consumo = s.id_unidade_consumo
JOIN zona_municipal z  ON z.id_zona = u.id_zona
JOIN endereco e        ON e.id_endereco = u.id_endereco
WHERE st.tipo_status <> 'Ativo'
ORDER BY st.tipo_status, s.id_sensor;

-- -----------------------------------------------------
-- Q10 | RF12 | Quais unidades passaram do limite diário de alerta em 10 dias ou mais?
-- Recursos: INNER JOIN (4 tabelas), COUNT, MAX, GROUP BY, HAVING, ORDER BY
-- -----------------------------------------------------
SELECT r.id_unidade_consumo                  AS unidade,
       COALESCE(cl.nome, cl.razao_social)    AS cliente,
       r.limite_kwh_diario,
       COUNT(*)                              AS dias_acima_do_limite,
       MAX(co.total_kwh)                     AS maior_consumo_kwh
FROM regra_alerta r
JOIN consumo co        ON co.id_unidade_consumo = r.id_unidade_consumo
                      AND co.total_kwh > r.limite_kwh_diario
JOIN unidade_consumo u ON u.id_unidade_consumo = r.id_unidade_consumo
JOIN clientes cl       ON cl.id_cliente = u.id_cliente
GROUP BY r.id_unidade_consumo, cl.nome, cl.razao_social, r.limite_kwh_diario
HAVING COUNT(*) >= 10
ORDER BY dias_acima_do_limite DESC;

-- -----------------------------------------------------
-- Q11 | RF09 e RF20 | Quais tarifas cadastradas nunca foram usadas em uma fatura?
-- Recursos: LEFT JOIN, IS NULL, ORDER BY
-- -----------------------------------------------------
SELECT t.id_tarifa, z.nome_zona, ti.nome_tipo, t.valor_kwh,
       t.data_inicio_vigencia, t.data_fim_vigencia
FROM tarifa t
LEFT JOIN fatura f     ON f.id_tarifa = t.id_tarifa
JOIN zona_municipal z  ON z.id_zona = t.id_zona
JOIN tipo_imovel ti    ON ti.id_tipo_imovel = t.id_tipo_imovel
WHERE f.id_fatura IS NULL
ORDER BY t.data_inicio_vigencia;

-- -----------------------------------------------------
-- Q12 | RF15 | Quais unidades consomem, em média, mais que a média do seu tipo de imóvel?
-- Recursos: INNER JOIN, subconsulta na cláusula FROM e subconsulta correlacionada no WHERE, AVG
-- -----------------------------------------------------
SELECT u.id_unidade_consumo, ti.nome_tipo,
       ROUND(m.media_unidade, 2) AS media_da_unidade_kwh,
       ROUND((SELECT AVG(c2.total_kwh)
              FROM consumo c2
              JOIN unidade_consumo u2 ON u2.id_unidade_consumo = c2.id_unidade_consumo
              WHERE u2.id_tipo_imovel = u.id_tipo_imovel), 2) AS media_do_tipo_kwh
FROM (SELECT id_unidade_consumo, AVG(total_kwh) AS media_unidade
      FROM consumo
      GROUP BY id_unidade_consumo) m
JOIN unidade_consumo u ON u.id_unidade_consumo = m.id_unidade_consumo
JOIN tipo_imovel ti    ON ti.id_tipo_imovel = u.id_tipo_imovel
WHERE m.media_unidade > (SELECT AVG(c3.total_kwh)
                         FROM consumo c3
                         JOIN unidade_consumo u3 ON u3.id_unidade_consumo = c3.id_unidade_consumo
                         WHERE u3.id_tipo_imovel = u.id_tipo_imovel)
ORDER BY ti.nome_tipo, media_da_unidade_kwh DESC;
