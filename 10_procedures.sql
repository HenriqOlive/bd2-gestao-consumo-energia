-- =====================================================
-- 10_procedures.sql — 3 stored procedures do banco consumo_energia
-- Executar DEPOIS dos scripts 01 a 07. Pode rodar mais de uma vez (DROP PROCEDURE IF EXISTS).
-- Estrutura (igual à vista em aula):
--   DELIMITER $$  ...  CREATE PROCEDURE nome(parâmetros)  BEGIN ... END $$  DELIMITER ;
--   Chamada:  CALL nome(valores, @variavel);   Resultado:  SELECT @variavel;
-- IN = parâmetro de entrada | OUT = parâmetro de saída (devolve um valor)
-- Os parâmetros começam com p_ ou têm nomes diferentes das colunas, para não haver confusão.
-- =====================================================
USE consumo_energia;

-- -----------------------------------------------------
-- P1 | RF09 | Fechamento do mês: gera as faturas de um mês e liga os dias de consumo a elas.
--      Regra: só fecha mês que já terminou. Não cria fatura que já existe.
--      Saída: quantas faturas foram criadas e uma mensagem.
-- -----------------------------------------------------
DROP PROCEDURE IF EXISTS Fechar_Fatura_Mes;

DELIMITER $$
CREATE PROCEDURE Fechar_Fatura_Mes(IN p_mes DATE, OUT qtde_faturas INT, OUT mensagem VARCHAR(100))
BEGIN
    DECLARE v_inicio DATE;
    DECLARE v_fim DATE;

    SET v_inicio = DATE_SUB(p_mes, INTERVAL DAYOFMONTH(p_mes) - 1 DAY);
    SET v_fim = LAST_DAY(p_mes);

    IF v_fim >= CURDATE() THEN
        SET qtde_faturas = 0;
        SET mensagem = 'Mes ainda nao terminou: nenhuma fatura gerada';
    ELSE
        -- 1) cria a fatura de cada unidade que ainda nao tem fatura desse mes
        INSERT INTO fatura (id_unidade_consumo, id_tarifa, mes_referencia, total_kwh, valor_total,
                            data_emissao, data_vencimento, status_pagamento)
        SELECT s.id_unidade_consumo,
               t.id_tarifa,
               v_inicio,
               s.total,
               ROUND(s.total * t.valor_kwh, 2),
               CURDATE(),
               DATE_ADD(CURDATE(), INTERVAL 25 DAY),
               'ABERTA'
        FROM (SELECT id_unidade_consumo, SUM(total_kwh) AS total
              FROM consumo
              WHERE data BETWEEN v_inicio AND v_fim
              GROUP BY id_unidade_consumo) s
        JOIN unidade_consumo u ON u.id_unidade_consumo = s.id_unidade_consumo
        JOIN tarifa t ON t.id_zona = u.id_zona
                     AND t.id_tipo_imovel = u.id_tipo_imovel
                     AND t.data_inicio_vigencia <= v_inicio
                     AND (t.data_fim_vigencia IS NULL OR t.data_fim_vigencia >= v_inicio)
        WHERE NOT EXISTS (SELECT 1 FROM fatura f
                          WHERE f.id_unidade_consumo = s.id_unidade_consumo
                            AND f.mes_referencia = v_inicio);

        SET qtde_faturas = ROW_COUNT();

        -- 2) liga os dias de consumo do mes a fatura da unidade
        UPDATE consumo c
        JOIN fatura f ON f.id_unidade_consumo = c.id_unidade_consumo
                     AND f.mes_referencia = v_inicio
        SET c.id_fatura = f.id_fatura
        WHERE c.id_fatura IS NULL
          AND c.data BETWEEN v_inicio AND v_fim;

        SET mensagem = 'Fechamento concluido';
    END IF;
END $$
DELIMITER ;

-- -----------------------------------------------------
-- P2 | RF09 | Registrar o pagamento de uma fatura.
--      Regra: não paga duas vezes a mesma fatura.
--      Saída: mensagem com o resultado.
-- -----------------------------------------------------
DROP PROCEDURE IF EXISTS Registrar_Pagamento_Fatura;

DELIMITER $$
CREATE PROCEDURE Registrar_Pagamento_Fatura(IN p_id_fatura INT, OUT mensagem VARCHAR(100))
BEGIN
    IF NOT EXISTS (SELECT 1 FROM fatura WHERE id_fatura = p_id_fatura) THEN
        SET mensagem = 'Fatura nao encontrada';
    ELSEIF (SELECT status_pagamento FROM fatura WHERE id_fatura = p_id_fatura) = 'PAGA' THEN
        SET mensagem = 'Fatura ja esta paga';
    ELSE
        UPDATE fatura
        SET status_pagamento = 'PAGA'
        WHERE id_fatura = p_id_fatura;
        SET mensagem = 'Pagamento registrado';
    END IF;
END $$
DELIMITER ;

-- -----------------------------------------------------
-- P3 | RF06 | Resumo do consumo de uma unidade em um período.
--      Entrada: unidade, data inicial e data final.
--      Saída: total, média e maior dia (em kWh) e quantos dias há registrados.
-- -----------------------------------------------------
DROP PROCEDURE IF EXISTS Consumo_Unidade_Periodo;

DELIMITER $$
CREATE PROCEDURE Consumo_Unidade_Periodo(IN p_unidade INT, IN p_data_ini DATE, IN p_data_fim DATE,
                                         OUT total_periodo DECIMAL(12,2), OUT media_periodo DECIMAL(10,2),
                                         OUT maior_dia DECIMAL(10,2), OUT qtde_dias INT)
BEGIN
    SELECT COALESCE(SUM(total_kwh), 0),
           COALESCE(ROUND(AVG(total_kwh), 2), 0),
           COALESCE(MAX(total_kwh), 0),
           COUNT(*)
    INTO total_periodo, media_periodo, maior_dia, qtde_dias
    FROM consumo
    WHERE id_unidade_consumo = p_unidade
      AND data BETWEEN p_data_ini AND p_data_fim;
END $$
DELIMITER ;

-- =====================================================
-- EXEMPLOS DE USO (rodar um de cada vez, como na aula: CALL e depois SELECT @variavel)
-- =====================================================

-- P1: outubro já está faturado -> 0 faturas novas
CALL Fechar_Fatura_Mes('2026-10-01', @qtde, @msg);
SELECT @qtde AS faturas_criadas, @msg AS mensagem;

-- P1: novembro ainda não terminou -> recusado
CALL Fechar_Fatura_Mes('2026-11-01', @qtde, @msg);
SELECT @qtde AS faturas_criadas, @msg AS mensagem;

-- P2: pagamento de uma fatura aberta (esta chamada MUDA a fatura 271 para PAGA)
CALL Registrar_Pagamento_Fatura(271, @msg);
SELECT @msg AS mensagem;                       -- Pagamento registrado

-- P2: repetir a mesma fatura -> recusado
CALL Registrar_Pagamento_Fatura(271, @msg);
SELECT @msg AS mensagem;                       -- Fatura ja esta paga

-- P2: fatura que não existe
CALL Registrar_Pagamento_Fatura(99999, @msg);
SELECT @msg AS mensagem;                       -- Fatura nao encontrada

-- P3: consumo da unidade 1 na primeira semana de outubro
CALL Consumo_Unidade_Periodo(1, '2026-10-01', '2026-10-07', @total, @media, @maior, @dias);
SELECT @total AS total_kwh, @media AS media_kwh, @maior AS maior_dia_kwh, @dias AS dias;
