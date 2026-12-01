-- =====================================================================
--  01_bank_vault.sql — ОТДЕЛЬНАЯ БД ДЛЯ IBAN (bank_vault)
--  Запуск:  psql -U postgres -f 01_bank_vault.sql
--  Затем:   02_bank_core.sql, 03_smoke_tests.sql
--
--  Зачем отдельная БД: утечка основной БД (ФИО, паспорта, переводы) не
--  раскрывает номера счетов, а утечка vault не раскрывает, чьи это счета.
--  Связь между БД логическая: по UUID-токену account_id (внешнего ключа
--  между разными БД в PostgreSQL быть не может).
--  Паспорт в vault НЕ дублируется — вместо него person_id (UUID).
--
--  ВСЕ ДАННЫЕ СИНТЕТИЧЕСКИЕ (п. 5.1.1 ТЗ): у IBAN контрольные цифры «00»,
--  поэтому это заведомо невалидные, нереальные номера.
-- =====================================================================
\set ON_ERROR_STOP on

-- ---------- Роли (кластерные, создаются один раз) ----------------------
-- app_agent    — инструменты ИИ-агента (поиск, черновики, логи). Видит только основную БД.
-- app_confirm  — сервис подтверждения/исполнения платежей (НЕ LLM).
-- vault_service — единственный, кто может читать IBAN.
-- Роли без LOGIN: для подключения выполните, например,
--   ALTER ROLE app_agent LOGIN PASSWORD '...';
DO $$
DECLARE r text;
BEGIN
  FOREACH r IN ARRAY ARRAY['app_agent','app_confirm','vault_service'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      EXECUTE format('CREATE ROLE %I NOLOGIN', r);
    END IF;
  END LOOP;
END $$;

SELECT 'CREATE DATABASE bank_vault ENCODING ''UTF8'' TEMPLATE template0'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'bank_vault')\gexec

\connect bank_vault
\set ON_ERROR_STOP on

CREATE SCHEMA IF NOT EXISTS vault;
SET search_path = vault, pg_temp;

-- ---------- IBAN ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS vault.ibans (
  account_id  uuid PRIMARY KEY,                 -- токен; тот же uuid в bank_core
  owner_type  text NOT NULL CHECK (owner_type IN ('person','counterparty')),
  owner_id    uuid NOT NULL,                    -- person_id / counterparty_id из bank_core
  iban        text NOT NULL UNIQUE
              CHECK (iban ~ '^BY[0-9]{2}[A-Z0-9]{4}[0-9]{4}[A-Z0-9]{16}$'),
  bic         text,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_ibans_owner ON vault.ibans (owner_type, owner_id);

-- ---------- Журнал каждого раскрытия IBAN (append-only) ---------------------
CREATE TABLE IF NOT EXISTS vault.iban_access_log (
  log_id       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  account_id   uuid        NOT NULL,
  requested_by text        NOT NULL DEFAULT current_user,
  purpose      text        NOT NULL,            -- «исполнение платежа», «сверка реквизитов»...
  transfer_id  uuid,                            -- токен перевода из bank_core
  accessed_at  timestamptz NOT NULL DEFAULT clock_timestamp()
);

CREATE OR REPLACE FUNCTION vault.forbid_modify() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'Таблица % только для добавления (append-only)', TG_TABLE_NAME
    USING ERRCODE = 'insufficient_privilege';
END $$;

DROP TRIGGER IF EXISTS trg_iban_log_ro ON vault.iban_access_log;
CREATE TRIGGER trg_iban_log_ro BEFORE UPDATE OR DELETE ON vault.iban_access_log
  FOR EACH ROW EXECUTE FUNCTION vault.forbid_modify();
DROP TRIGGER IF EXISTS trg_iban_log_ro_trunc ON vault.iban_access_log;
CREATE TRIGGER trg_iban_log_ro_trunc BEFORE TRUNCATE ON vault.iban_access_log
  FOR EACH STATEMENT EXECUTE FUNCTION vault.forbid_modify();

-- Единственная точка чтения IBAN: каждый вызов пишется в журнал.
CREATE OR REPLACE FUNCTION vault.get_iban(
  p_account_id  uuid,
  p_purpose     text,
  p_transfer_id uuid DEFAULT NULL
) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = vault, pg_temp AS $$
DECLARE v_iban text;
BEGIN
  IF p_purpose IS NULL OR btrim(p_purpose) = '' THEN
    RAISE EXCEPTION 'Укажите цель доступа к IBAN';
  END IF;
  SELECT iban INTO v_iban FROM vault.ibans WHERE account_id = p_account_id;
  IF v_iban IS NULL THEN
    RAISE EXCEPTION 'Счёт % не найден в хранилище', p_account_id USING ERRCODE = 'no_data_found';
  END IF;
  INSERT INTO vault.iban_access_log (account_id, purpose, transfer_id)
  VALUES (p_account_id, p_purpose, p_transfer_id);
  RETURN v_iban;
END $$;

-- Маска для отображения в основной БД и в чате: BY00••••••••••••••••••••0001
CREATE OR REPLACE FUNCTION vault.mask_iban(p_iban text) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
  SELECT left(p_iban, 4) || repeat('•', length(p_iban) - 8) || right(p_iban, 4)
$$;

-- ---------- Права --------------------------------------------------------
REVOKE ALL ON SCHEMA vault FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA vault FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA vault FROM PUBLIC;
GRANT USAGE ON SCHEMA vault TO vault_service;
GRANT EXECUTE ON FUNCTION vault.get_iban(uuid, text, uuid), vault.mask_iban(text) TO vault_service;
-- Ни app_agent, ни app_confirm прямого доступа к vault не имеют.

-- ---------- Синтетические данные ---------------------------------------
-- UUID совпадают с bank_core (02_bank_core.sql).
INSERT INTO vault.ibans (account_id, owner_type, owner_id, iban, bic) VALUES
  -- счета клиентов (ИП)
  ('b0000000-0000-4000-8000-000000000001','person','a0000000-0000-4000-8000-000000000001','BY00SYNT30130000000000000001','SYNTBY2X'),
  ('b0000000-0000-4000-8000-000000000002','person','a0000000-0000-4000-8000-000000000002','BY00SYNT30130000000000000002','SYNTBY2X'),
  ('b0000000-0000-4000-8000-000000000003','person','a0000000-0000-4000-8000-000000000003','BY00SYNT30130000000000000003','SYNTBY2X'),
  -- счета контрагентов
  ('d0000000-0000-4000-8000-000000000001','counterparty','c0000000-0000-4000-8000-000000000001','BY00SYNT30130000000000000101','SYNTBY2X'),
  ('d0000000-0000-4000-8000-000000000002','counterparty','c0000000-0000-4000-8000-000000000002','BY00SYNT30130000000000000102','SYNTBY2X'),
  ('d0000000-0000-4000-8000-000000000003','counterparty','c0000000-0000-4000-8000-000000000003','BY00SYNT30130000000000000103','SYNTBY2X'),
  ('d0000000-0000-4000-8000-000000000004','counterparty','c0000000-0000-4000-8000-000000000004','BY00SYNT30130000000000000104','SYNTBY2X'),
  ('d0000000-0000-4000-8000-000000000005','counterparty','c0000000-0000-4000-8000-000000000005','BY00SYNT30130000000000000105','SYNTBY2X'),
  ('d0000000-0000-4000-8000-000000000006','counterparty','c0000000-0000-4000-8000-000000000006','BY00SYNT30130000000000000106','SYNTBY2X'),
  ('d0000000-0000-4000-8000-000000000007','counterparty','c0000000-0000-4000-8000-000000000007','BY00SYNT30130000000000000107','SYNTBY2X'),
  ('d0000000-0000-4000-8000-000000000008','counterparty','c0000000-0000-4000-8000-000000000008','BY00SYNT30130000000000000108','SYNTBY2X')
ON CONFLICT (account_id) DO NOTHING;
