-- =====================================================
-- Banco de Dados II - UNIVAP
-- Criação do banco e das tabelas
-- Banco: Sistema Inteligente de Gestão e Monitoramento
-- de Consumo de Energia
-- =====================================================

CREATE DATABASE consumo_energia CHARACTER SET utf8mb4;
USE consumo_energia;

-- ---------- Tabelas de apoio ----------

CREATE TABLE endereco (
  id_endereco INT NOT NULL AUTO_INCREMENT,
  logradouro  VARCHAR(100) NOT NULL,
  numero      INT NULL,
  complemento VARCHAR(50) NULL,
  bairro      VARCHAR(50) NOT NULL,
  cep         CHAR(8) NOT NULL,
  cidade      VARCHAR(100) NOT NULL,
  estado      CHAR(2) NOT NULL,
  PRIMARY KEY (id_endereco)
);

CREATE TABLE tipo_imovel (
  id_tipo_imovel INT NOT NULL AUTO_INCREMENT,
  nome_tipo      VARCHAR(20) NOT NULL,
  PRIMARY KEY (id_tipo_imovel),
  UNIQUE (nome_tipo)
);

CREATE TABLE zona_municipal (
  id_zona   INT NOT NULL AUTO_INCREMENT,
  nome_zona VARCHAR(20) NOT NULL,
  PRIMARY KEY (id_zona),
  UNIQUE (nome_zona)
);

CREATE TABLE status_sensor (
  id_status   INT NOT NULL AUTO_INCREMENT,
  tipo_status VARCHAR(20) NOT NULL,
  PRIMARY KEY (id_status),
  UNIQUE (tipo_status)
);

CREATE TABLE modelo_sensor (
  id_modelo   INT NOT NULL AUTO_INCREMENT,
  nome_modelo VARCHAR(100) NOT NULL,
  fabricante  VARCHAR(100) NOT NULL,
  PRIMARY KEY (id_modelo)
);

CREATE TABLE funcionario (
  id_funcionario INT NOT NULL AUTO_INCREMENT,
  nome           VARCHAR(100) NOT NULL,
  cargo          VARCHAR(30) NOT NULL,
  setor          VARCHAR(50) NOT NULL,
  PRIMARY KEY (id_funcionario)
);

-- ---------- Clientes e unidades ----------

-- N clientes : 1 endereço (vários clientes podem dividir o mesmo endereço)
CREATE TABLE clientes (
  id_cliente   INT NOT NULL AUTO_INCREMENT,
  id_endereco  INT NOT NULL,
  tipo_pessoa  CHAR(2) NOT NULL,
  cpf          CHAR(11) NULL,
  cnpj         CHAR(14) NULL,
  nome         VARCHAR(100) NULL,
  razao_social VARCHAR(100) NULL,
  email        VARCHAR(100) NULL,
  telefone     VARCHAR(15) NULL,
  PRIMARY KEY (id_cliente),
  UNIQUE (cpf),
  UNIQUE (cnpj),
  FOREIGN KEY (id_endereco) REFERENCES endereco (id_endereco),
  CONSTRAINT ck_clientes_tipo_pessoa CHECK (
    (tipo_pessoa = 'PF' AND cpf IS NOT NULL AND cnpj IS NULL AND nome IS NOT NULL)
    OR
    (tipo_pessoa = 'PJ' AND cnpj IS NOT NULL AND cpf IS NULL AND razao_social IS NOT NULL)
  )
);

-- 1 unidade : 1 endereço (id_endereco UNIQUE)
CREATE TABLE unidade_consumo (
  id_unidade_consumo INT NOT NULL AUTO_INCREMENT,
  id_cliente         INT NOT NULL,
  id_endereco        INT NOT NULL,
  id_zona            INT NOT NULL,
  id_tipo_imovel     INT NOT NULL,
  PRIMARY KEY (id_unidade_consumo),
  UNIQUE (id_endereco),
  FOREIGN KEY (id_cliente)     REFERENCES clientes (id_cliente),
  FOREIGN KEY (id_endereco)    REFERENCES endereco (id_endereco),
  FOREIGN KEY (id_zona)        REFERENCES zona_municipal (id_zona),
  FOREIGN KEY (id_tipo_imovel) REFERENCES tipo_imovel (id_tipo_imovel)
);

-- ---------- Sensores ----------

CREATE TABLE sensor (
  id_sensor                 INT NOT NULL AUTO_INCREMENT,
  id_unidade_consumo        INT NOT NULL,
  id_modelo                 INT NOT NULL,
  id_status                 INT NOT NULL,
  id_funcionario_instalador INT NOT NULL,
  numero_serie              VARCHAR(45) NOT NULL,
  data_instalacao_sensor    DATE NOT NULL,
  PRIMARY KEY (id_sensor),
  UNIQUE (numero_serie),
  FOREIGN KEY (id_unidade_consumo)        REFERENCES unidade_consumo (id_unidade_consumo),
  FOREIGN KEY (id_modelo)                 REFERENCES modelo_sensor (id_modelo),
  FOREIGN KEY (id_status)                 REFERENCES status_sensor (id_status),
  FOREIGN KEY (id_funcionario_instalador) REFERENCES funcionario (id_funcionario)
);

-- ---------- Tarifa, meta e alerta ----------

-- data_fim_vigencia NULL = vigência em aberto
CREATE TABLE tarifa (
  id_tarifa            INT NOT NULL AUTO_INCREMENT,
  id_zona              INT NOT NULL,
  id_tipo_imovel       INT NOT NULL,
  valor_kwh            DECIMAL(10,4) NOT NULL,
  data_inicio_vigencia DATE NOT NULL,
  data_fim_vigencia    DATE NULL,
  PRIMARY KEY (id_tarifa),
  FOREIGN KEY (id_zona)        REFERENCES zona_municipal (id_zona),
  FOREIGN KEY (id_tipo_imovel) REFERENCES tipo_imovel (id_tipo_imovel),
  CONSTRAINT ck_tarifa_vigencia CHECK (
    data_fim_vigencia IS NULL OR data_fim_vigencia >= data_inicio_vigencia
  )
);

CREATE TABLE meta_consumo (
  id_meta            INT NOT NULL AUTO_INCREMENT,
  id_unidade_consumo INT NOT NULL,
  data_referente     DATE NOT NULL,
  valor_meta_kwh     DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (id_meta),
  UNIQUE (id_unidade_consumo, data_referente),
  FOREIGN KEY (id_unidade_consumo) REFERENCES unidade_consumo (id_unidade_consumo)
);

CREATE TABLE regra_alerta (
  id_regra           INT NOT NULL AUTO_INCREMENT,
  id_unidade_consumo INT NOT NULL,
  limite_kwh_diario  DECIMAL(12,2) NULL,
  limite_kwh_mensal  DECIMAL(12,2) NULL,
  PRIMARY KEY (id_regra),
  FOREIGN KEY (id_unidade_consumo) REFERENCES unidade_consumo (id_unidade_consumo)
);

-- ---------- Fatura (mensal) e consumo (diário) ----------

-- Uma fatura por unidade por mês (mes_referencia = dia 1 do mês)
CREATE TABLE fatura (
  id_fatura          INT NOT NULL AUTO_INCREMENT,
  id_unidade_consumo INT NOT NULL,
  id_tarifa          INT NOT NULL,
  mes_referencia     DATE NOT NULL,
  total_kwh          DECIMAL(10,2) NOT NULL,
  valor_total        DECIMAL(10,2) NOT NULL,
  data_emissao       DATE NOT NULL,
  PRIMARY KEY (id_fatura),
  UNIQUE (id_unidade_consumo, mes_referencia),
  FOREIGN KEY (id_unidade_consumo) REFERENCES unidade_consumo (id_unidade_consumo),
  FOREIGN KEY (id_tarifa)          REFERENCES tarifa (id_tarifa)
);

-- Um registro por unidade por dia. id_fatura NULL = dia ainda não faturado
CREATE TABLE consumo (
  id_consumo         INT NOT NULL AUTO_INCREMENT,
  id_unidade_consumo INT NOT NULL,
  id_fatura          INT NULL,
  data               DATE NOT NULL,
  total_kwh          DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (id_consumo),
  UNIQUE (id_unidade_consumo, data),
  FOREIGN KEY (id_unidade_consumo) REFERENCES unidade_consumo (id_unidade_consumo),
  FOREIGN KEY (id_fatura)          REFERENCES fatura (id_fatura)
);
