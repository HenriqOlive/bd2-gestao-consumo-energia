USE consumo_energia;

-- 1. fatura: status de pagamento (DEFAULT + CHECK)
ALTER TABLE fatura
  ADD COLUMN status_pagamento VARCHAR(10) NOT NULL DEFAULT 'ABERTA',
  ADD CONSTRAINT ck_fatura_status
    CHECK (status_pagamento IN ('ABERTA', 'PAGA', 'ATRASADA'));

-- 2. fatura: data de vencimento
ALTER TABLE fatura
  ADD COLUMN data_vencimento DATE NULL AFTER data_emissao;

-- 3. clientes: data de cadastro (DEFAULT automático)
ALTER TABLE clientes
  ADD COLUMN data_cadastro TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP;

-- 4. unidade_consumo: ativa/inativa (DEFAULT numérico)
ALTER TABLE unidade_consumo
  ADD COLUMN ativa TINYINT(1) NOT NULL DEFAULT 1;

-- 5. CHECKs de valores não negativos em colunas existentes
ALTER TABLE fatura
  ADD CONSTRAINT ck_fatura_valores CHECK (valor_total >= 0 AND total_kwh >= 0);

ALTER TABLE consumo
  ADD CONSTRAINT ck_consumo_kwh CHECK (total_kwh >= 0);
