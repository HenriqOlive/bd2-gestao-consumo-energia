-- =====================================================
-- 03_dml_dados_iniciais.sql — DML: INSERT dos dados fixos
-- Executar DEPOIS de 01_ddl_create.sql e 02_ddl_alter.sql
-- =====================================================
USE consumo_energia;

-- Dados fixos das tabelas de apoio
INSERT INTO status_sensor (id_status, tipo_status) VALUES
  (1, 'Ativo'),
  (2, 'Inativo'),
  (3, 'Manutenção'),
  (4, 'Defeito');

INSERT INTO zona_municipal (id_zona, nome_zona) VALUES
  (1, 'Sul'),
  (2, 'Leste'),
  (3, 'Norte'),
  (4, 'Oeste'),
  (5, 'Central'),
  (6, 'Rural');

INSERT INTO tipo_imovel (id_tipo_imovel, nome_tipo) VALUES
  (1, 'Residencial'),
  (2, 'Comercial'),
  (3, 'Industrial'),
  (4, 'Rural');
