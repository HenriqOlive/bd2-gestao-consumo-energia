-- =====================================================
-- 11_triggers.sql — 3 triggers do banco consumo_energia
-- Executar DEPOIS dos scripts 01 a 07. Pode rodar mais de uma vez (DROP TRIGGER IF EXISTS).
-- Regra protegida: a fatura é igual à soma dos dias de consumo. Por isso, um dia de consumo
-- que já entrou em uma fatura não pode mais ser incluído, alterado ou apagado.
-- Estrutura (igual à vista em aula): DELIMITER $$ ... CREATE TRIGGER ... END $$ DELIMITER ;
-- Quando a regra é violada, a trigger interrompe o comando com SIGNAL e uma mensagem (erro 1644).
-- =====================================================
USE consumo_energia;

-- -----------------------------------------------------
-- T1 | BEFORE INSERT em consumo | Validação
--      Recusa consumo com data futura e consumo de um mês que a unidade já tem faturado.
-- -----------------------------------------------------
DROP TRIGGER IF EXISTS trg_consumo_antes_insert;

DELIMITER $$
CREATE TRIGGER trg_consumo_antes_insert
BEFORE INSERT ON consumo
FOR EACH ROW
BEGIN
    IF NEW.data > CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Nao e permitido lancar consumo com data futura';
    END IF;

    IF EXISTS (SELECT 1 FROM fatura f
               WHERE f.id_unidade_consumo = NEW.id_unidade_consumo
                 AND f.mes_referencia = DATE_SUB(NEW.data, INTERVAL DAYOFMONTH(NEW.data) - 1 DAY)) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Mes ja faturado para esta unidade: consumo nao pode ser incluido';
    END IF;
END $$
DELIMITER ;

-- -----------------------------------------------------
-- T2 | BEFORE UPDATE em consumo | Integridade
--      Recusa alterar um dia que já está em uma fatura.
--      (Preencher id_fatura de um dia ainda sem fatura continua permitido: é o fechamento do mês.)
-- -----------------------------------------------------
DROP TRIGGER IF EXISTS trg_consumo_antes_update;

DELIMITER $$
CREATE TRIGGER trg_consumo_antes_update
BEFORE UPDATE ON consumo
FOR EACH ROW
BEGIN
    IF OLD.id_fatura IS NOT NULL
       AND (NEW.total_kwh <> OLD.total_kwh
            OR NEW.data <> OLD.data
            OR NEW.id_unidade_consumo <> OLD.id_unidade_consumo
            OR NOT (NEW.id_fatura <=> OLD.id_fatura)) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Dia ja faturado: o consumo nao pode ser alterado';
    END IF;
END $$
DELIMITER ;

-- -----------------------------------------------------
-- T3 | BEFORE DELETE em consumo | Integridade
--      Recusa apagar um dia que já está em uma fatura.
-- -----------------------------------------------------
DROP TRIGGER IF EXISTS trg_consumo_antes_delete;

DELIMITER $$
CREATE TRIGGER trg_consumo_antes_delete
BEFORE DELETE ON consumo
FOR EACH ROW
BEGIN
    IF OLD.id_fatura IS NOT NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Dia ja faturado: o consumo nao pode ser apagado';
    END IF;
END $$
DELIMITER ;

-- =====================================================
-- EXEMPLOS: o que as triggers permitem (INSERT, UPDATE e DELETE que FUNCIONAM)
-- Dia de novembro, ainda sem fatura. No final o banco volta a ficar como estava.
-- =====================================================

-- Inclui um consumo de 23/11 da unidade 1 (permitido: nao e futuro e novembro nao esta faturado)
INSERT INTO consumo (id_unidade_consumo, data, total_kwh)
VALUES (1, '2026-11-23', 15.50);

-- Altera o valor desse dia (permitido: ainda nao tem fatura)
UPDATE consumo
SET total_kwh = 16.20
WHERE id_unidade_consumo = 1 AND data = '2026-11-23';

SELECT id_unidade_consumo, data, total_kwh, id_fatura
FROM consumo
WHERE id_unidade_consumo = 1 AND data = '2026-11-23';        -- 16.20, sem fatura

-- Apaga o dia (permitido: ainda nao tem fatura)
DELETE FROM consumo
WHERE id_unidade_consumo = 1 AND data = '2026-11-23';

-- =====================================================
-- EXEMPLOS QUE DEVEM FALHAR (por isso estão comentados: o erro interrompe o script).
-- Rode um por vez, tirando os "-- " do começo da linha. A mensagem esperada está ao lado.
-- =====================================================

-- T1: data futura
-- INSERT INTO consumo (id_unidade_consumo, data, total_kwh) VALUES (1, '2026-12-31', 10.00);
--     Erro 1644: Nao e permitido lancar consumo com data futura

-- T1: mês que a unidade já tem faturado (outubro)
-- INSERT INTO consumo (id_unidade_consumo, data, total_kwh) VALUES (1, '2026-10-15', 10.00);
--     Erro 1644: Mes ja faturado para esta unidade: consumo nao pode ser incluido

-- T2: alterar um dia que já está em fatura
-- UPDATE consumo SET total_kwh = 1.00 WHERE id_unidade_consumo = 1 AND data = '2026-10-15';
--     Erro 1644: Dia ja faturado: o consumo nao pode ser alterado

-- T3: apagar um dia que já está em fatura
-- DELETE FROM consumo WHERE id_unidade_consumo = 1 AND data = '2026-10-15';
--     Erro 1644: Dia ja faturado: o consumo nao pode ser apagado

-- Conferência: as triggers criadas (esperado: 3)
SELECT trigger_name, event_manipulation, action_timing, event_object_table
FROM information_schema.triggers
WHERE trigger_schema = 'consumo_energia'
ORDER BY event_manipulation;
