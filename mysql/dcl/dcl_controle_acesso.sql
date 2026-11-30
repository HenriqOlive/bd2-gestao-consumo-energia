-- =====================================================================
-- 2.11 DCL E CONTROLE DE ACESSO
-- Banco: consumo_energia (MySQL / MariaDB)
-- Perfis: Administrador, Operador, Analista
-- Comandos demonstrados: CREATE USER, GRANT, REVOKE, SHOW GRANTS
-- Execute este script logado como root (ou outro usuário com privilégio
-- de administração).
-- =====================================================================

USE consumo_energia;

-- =====================================================================
-- 0) LIMPEZA (permite rodar o script mais de uma vez)
-- =====================================================================
DROP USER IF EXISTS 'admin_energia'@'localhost';
DROP USER IF EXISTS 'operador_energia'@'localhost';
DROP USER IF EXISTS 'analista_energia'@'localhost';

-- =====================================================================
-- 1) CREATE USER - criação de um usuário para cada perfil
-- =====================================================================
CREATE USER 'admin_energia'@'localhost'    IDENTIFIED BY 'Admin@123';
CREATE USER 'operador_energia'@'localhost' IDENTIFIED BY 'Oper@123';
CREATE USER 'analista_energia'@'localhost' IDENTIFIED BY 'Anal@123';

-- =====================================================================
-- 2) GRANT - concessão de permissões
-- =====================================================================

-- ---------------------------------------------------------------------
-- PERFIL 1: ADMINISTRADOR
-- Leitura e escrita em todas as tabelas do banco.
-- ---------------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE, DELETE
    ON consumo_energia.* TO 'admin_energia'@'localhost';

-- ---------------------------------------------------------------------
-- PERFIL 2: OPERADOR
-- Lê todas as tabelas, mas só escreve nas tabelas operacionais
-- (consumo, fatura e sensor). Nunca recebe DELETE.
-- ---------------------------------------------------------------------
GRANT SELECT ON consumo_energia.* TO 'operador_energia'@'localhost';

GRANT INSERT, UPDATE ON consumo_energia.consumo TO 'operador_energia'@'localhost';
GRANT INSERT, UPDATE ON consumo_energia.fatura  TO 'operador_energia'@'localhost';
GRANT INSERT, UPDATE ON consumo_energia.sensor  TO 'operador_energia'@'localhost';

-- ---------------------------------------------------------------------
-- PERFIL 3: ANALISTA
-- Somente consulta (SELECT) e apenas no que é necessário para análise:
-- as views de relatório e as tabelas consumo e meta_consumo.
-- Não acessa 'clientes' (contém CPF, CNPJ, e-mail e telefone).
-- ---------------------------------------------------------------------
GRANT SELECT ON consumo_energia.v_consumo_mensal_unidade TO 'analista_energia'@'localhost';
GRANT SELECT ON consumo_energia.v_consumo_por_zona       TO 'analista_energia'@'localhost';
GRANT SELECT ON consumo_energia.v_faturas_pendentes      TO 'analista_energia'@'localhost';
GRANT SELECT ON consumo_energia.v_sensores_com_problema  TO 'analista_energia'@'localhost';
GRANT SELECT ON consumo_energia.consumo                  TO 'analista_energia'@'localhost';
GRANT SELECT ON consumo_energia.meta_consumo             TO 'analista_energia'@'localhost';

-- Permissões ANTES do REVOKE (tire print para o relatório)
SHOW GRANTS FOR 'operador_energia'@'localhost';
SHOW GRANTS FOR 'analista_energia'@'localhost';

-- =====================================================================
-- 3) REVOKE - retirada de permissões
-- =====================================================================

-- Exemplo 1: o operador deixa de poder alterar faturas
REVOKE UPDATE ON consumo_energia.fatura FROM 'operador_energia'@'localhost';

-- Exemplo 2: o analista deixa de acessar a tabela consumo
-- (continua consultando os dados agregados pelas views)
REVOKE SELECT ON consumo_energia.consumo FROM 'analista_energia'@'localhost';

-- =====================================================================
-- 4) CONFERÊNCIA DAS PERMISSÕES FINAIS
-- =====================================================================
SHOW GRANTS FOR 'admin_energia'@'localhost';
SHOW GRANTS FOR 'operador_energia'@'localhost';
SHOW GRANTS FOR 'analista_energia'@'localhost';


-- =====================================================================
-- 5) TESTES DAS PERMISSÕES  (executar CONECTADO com cada usuário)
--    Terminal: mysql -u <usuario> -p consumo_energia
--    Estão comentados para não dar erro ao rodar o script como root.
-- =====================================================================

-- ------------------ Conectado como: analista_energia ------------------
-- SELECT * FROM v_consumo_por_zona;            -- OK
-- SELECT * FROM v_faturas_pendentes;           -- OK
-- SELECT * FROM clientes;                      -- ERRO: SELECT command denied
-- SELECT * FROM consumo;                       -- ERRO (após o REVOKE)
-- DELETE FROM meta_consumo WHERE id_meta = 1;  -- ERRO: DELETE command denied

-- ------------------ Conectado como: operador_energia ------------------
-- SELECT * FROM clientes LIMIT 5;              -- OK (leitura geral)
-- INSERT INTO consumo (id_unidade_consumo, data, total_kwh)
--        VALUES (1, CURDATE(), 12.50);          -- OK
-- UPDATE fatura SET status_pagamento = 'PAGA'
--        WHERE id_fatura = 1;                   -- ERRO (após o REVOKE)
-- DELETE FROM consumo WHERE id_consumo = 1;     -- ERRO: nunca recebeu DELETE
-- UPDATE clientes SET telefone = '0'
--        WHERE id_cliente = 1;                  -- ERRO: sem escrita em clientes

-- ------------------ Conectado como: admin_energia ---------------------
-- UPDATE funcionario SET cargo = 'Supervisor'
--        WHERE id_funcionario = 1;              -- OK
-- SELECT * FROM clientes LIMIT 5;               -- OK
