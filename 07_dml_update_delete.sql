-- =====================================================
-- 07_dml_update_delete.sql — DML: exemplos de UPDATE e DELETE
-- Executar DEPOIS do 06.
-- Os UPDATE alteram registros reais. Os DELETE agem em registros criados aqui
-- mesmo (inseridos e depois apagados), para o banco manter os mesmos totais.
-- =====================================================
USE consumo_energia;

-- ---------------------------------------------------------
-- UPDATE
-- ---------------------------------------------------------

-- 1. Pagamento registrado: a fatura de setembro da unidade 7 estava atrasada
UPDATE fatura
SET status_pagamento = 'PAGA'
WHERE id_unidade_consumo = 7
  AND mes_referencia = '2026-09-01';

-- 2. Fim da manutenção: o sensor 23 volta a ficar ativo
UPDATE sensor
SET id_status = (SELECT id_status FROM status_sensor WHERE tipo_status = 'Ativo')
WHERE id_sensor = 23;

-- 3. Cliente encerrou o contrato: a unidade 9 fica inativa (o histórico é preservado)
UPDATE unidade_consumo
SET ativa = 0
WHERE id_unidade_consumo = 9;

-- 4. Ajuste da regra de alerta: novo limite diário da unidade 21
UPDATE regra_alerta
SET limite_kwh_diario = 16.00
WHERE id_unidade_consumo = 21;

-- 5. Correção de uma leitura errada em 22/11 (unidade 38).
--    Só vale para dia ainda NÃO faturado: se o dia já estiver em uma fatura, nada é alterado.
UPDATE consumo
SET total_kwh = 36.40
WHERE id_unidade_consumo = 38
  AND data = '2026-11-22'
  AND id_fatura IS NULL;

-- ---------------------------------------------------------
-- DELETE
-- ---------------------------------------------------------

-- 1. Lançamento de consumo errado (999,99 kWh em 23/11, unidade 1): inclui e remove.
INSERT INTO consumo (id_unidade_consumo, data, total_kwh)
VALUES (1, '2026-11-23', 999.99);

DELETE FROM consumo
WHERE id_unidade_consumo = 1
  AND data = '2026-11-23'
  AND id_fatura IS NULL;

-- 2. Tarifa antiga de 2024, encerrada e sem nenhuma fatura: inclui e remove.
INSERT INTO tarifa (id_zona, id_tipo_imovel, valor_kwh, data_inicio_vigencia, data_fim_vigencia)
VALUES (6, 1, 0.6000, '2024-01-01', '2024-12-31');

DELETE FROM tarifa
WHERE id_zona = 6
  AND id_tipo_imovel = 1
  AND data_inicio_vigencia = '2024-01-01'
  AND id_tarifa NOT IN (SELECT id_tarifa FROM fatura);

-- 3. Cliente de teste com endereço próprio: por causa das chaves estrangeiras,
--    primeiro se apaga o cliente (filho) e só depois o endereço (pai).
INSERT INTO endereco (logradouro, numero, bairro, cep, cidade, estado)
VALUES ('Rua do Teste', 1, 'Centro', '12200000', 'São José dos Campos', 'SP');
SET @id_end = LAST_INSERT_ID();

INSERT INTO clientes (id_endereco, tipo_pessoa, cpf, nome)
VALUES (@id_end, 'PF', '90000009999', 'Cliente de Teste');
SET @id_cli = LAST_INSERT_ID();

DELETE FROM clientes WHERE id_cliente = @id_cli;
DELETE FROM endereco WHERE id_endereco = @id_end;

-- 4. Demonstração da integridade referencial (deve FALHAR, por isso está comentado).
--    Tire os dois traços para executar: o banco recusa, pois o cliente 1 tem unidade de consumo.
-- DELETE FROM clientes WHERE id_cliente = 1;
--   Erro esperado: 1451 - Cannot delete or update a parent row: a foreign key constraint fails

-- ---------------------------------------------------------
-- Conferência do que mudou (resultado esperado ao lado)
-- ---------------------------------------------------------
SELECT 'fatura 7 em set/2026' AS item, status_pagamento AS valor
FROM fatura WHERE id_unidade_consumo = 7 AND mes_referencia = '2026-09-01'                 -- PAGA
UNION ALL SELECT 'sensor 23', st.tipo_status
FROM sensor s JOIN status_sensor st USING (id_status) WHERE s.id_sensor = 23               -- Ativo
UNION ALL SELECT 'unidade 9 ativa', ativa FROM unidade_consumo WHERE id_unidade_consumo = 9 -- 0
UNION ALL SELECT 'limite diario unidade 21', limite_kwh_diario
FROM regra_alerta WHERE id_unidade_consumo = 21                                            -- 16.00
UNION ALL SELECT 'consumo unidade 38 em 22/11', total_kwh
FROM consumo WHERE id_unidade_consumo = 38 AND data = '2026-11-22'                         -- 36.40
UNION ALL SELECT 'total em consumo', COUNT(*) FROM consumo                                 -- 10300
UNION ALL SELECT 'total em tarifa', COUNT(*) FROM tarifa                                   -- 27
UNION ALL SELECT 'total em clientes', COUNT(*) FROM clientes                               -- 35
UNION ALL SELECT 'total em endereco', COUNT(*) FROM endereco;                              -- 55
