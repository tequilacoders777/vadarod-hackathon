-- =====================================================================
--  supabase_full.sql — вся БД одним файлом для Supabase SQL Editor
--  Схема `iban_vault` (IBAN; имя `vault` в Supabase занято расширением Vault) — отдельная от `core` (основные данные); в Supabase одна БД,
--  поэтому изоляция идёт схемами, ролями и RLS. Схемы core/iban_vault НЕ добавляйте в
--  Settings → API → Exposed schemas: тогда они недоступны через REST (anon/authenticated).
--  Запускается повторно без дублей. Все данные синтетические.
-- =====================================================================
DO $$
DECLARE r text;
BEGIN
  FOREACH r IN ARRAY ARRAY['app_agent','app_confirm','vault_service'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      EXECUTE format('CREATE ROLE %I NOLOGIN', r);
    END IF;
  END LOOP;
END $$;


CREATE SCHEMA IF NOT EXISTS iban_vault;
SET search_path = iban_vault, pg_temp;

-- ---------- IBAN ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS iban_vault.ibans (
  account_id  uuid PRIMARY KEY,                 -- токен; тот же uuid в bank_core
  owner_type  text NOT NULL CHECK (owner_type IN ('person','counterparty')),
  owner_id    uuid NOT NULL,                    -- person_id / counterparty_id из bank_core
  iban        text NOT NULL UNIQUE
              CHECK (iban ~ '^BY[0-9]{2}[A-Z0-9]{4}[0-9]{4}[A-Z0-9]{16}$'),
  bic         text,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_ibans_owner ON iban_vault.ibans (owner_type, owner_id);

-- ---------- Журнал каждого раскрытия IBAN (append-only) ---------------------
CREATE TABLE IF NOT EXISTS iban_vault.iban_access_log (
  log_id       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  account_id   uuid        NOT NULL,
  requested_by text        NOT NULL DEFAULT current_user,
  purpose      text        NOT NULL,            -- «исполнение платежа», «сверка реквизитов»...
  transfer_id  uuid,                            -- токен перевода из bank_core
  accessed_at  timestamptz NOT NULL DEFAULT clock_timestamp()
);

CREATE OR REPLACE FUNCTION iban_vault.forbid_modify() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'Таблица % только для добавления (append-only)', TG_TABLE_NAME
    USING ERRCODE = 'insufficient_privilege';
END $$;

DROP TRIGGER IF EXISTS trg_iban_log_ro ON iban_vault.iban_access_log;
CREATE TRIGGER trg_iban_log_ro BEFORE UPDATE OR DELETE ON iban_vault.iban_access_log
  FOR EACH ROW EXECUTE FUNCTION iban_vault.forbid_modify();
DROP TRIGGER IF EXISTS trg_iban_log_ro_trunc ON iban_vault.iban_access_log;
CREATE TRIGGER trg_iban_log_ro_trunc BEFORE TRUNCATE ON iban_vault.iban_access_log
  FOR EACH STATEMENT EXECUTE FUNCTION iban_vault.forbid_modify();

-- Единственная точка чтения IBAN: каждый вызов пишется в журнал.
CREATE OR REPLACE FUNCTION iban_vault.get_iban(
  p_account_id  uuid,
  p_purpose     text,
  p_transfer_id uuid DEFAULT NULL
) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = iban_vault, pg_temp AS $$
DECLARE v_iban text;
BEGIN
  IF p_purpose IS NULL OR btrim(p_purpose) = '' THEN
    RAISE EXCEPTION 'Укажите цель доступа к IBAN';
  END IF;
  SELECT iban INTO v_iban FROM iban_vault.ibans WHERE account_id = p_account_id;
  IF v_iban IS NULL THEN
    RAISE EXCEPTION 'Счёт % не найден в хранилище', p_account_id USING ERRCODE = 'no_data_found';
  END IF;
  INSERT INTO iban_vault.iban_access_log (account_id, purpose, transfer_id)
  VALUES (p_account_id, p_purpose, p_transfer_id);
  RETURN v_iban;
END $$;

-- Маска для отображения в основной БД и в чате: BY00••••••••••••••••••••0001
CREATE OR REPLACE FUNCTION iban_vault.mask_iban(p_iban text) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
  SELECT left(p_iban, 4) || repeat('•', length(p_iban) - 8) || right(p_iban, 4)
$$;

-- ---------- Права --------------------------------------------------------
REVOKE ALL ON SCHEMA iban_vault FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA iban_vault FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA iban_vault FROM PUBLIC;
GRANT USAGE ON SCHEMA iban_vault TO vault_service;
GRANT EXECUTE ON FUNCTION iban_vault.get_iban(uuid, text, uuid), iban_vault.mask_iban(text) TO vault_service;
-- Ни app_agent, ни app_confirm прямого доступа к iban_vault не имеют.

-- ---------- Синтетические данные ---------------------------------------
-- UUID совпадают с bank_core (02_bank_core.sql).
INSERT INTO iban_vault.ibans (account_id, owner_type, owner_id, iban, bic) VALUES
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

CREATE SCHEMA IF NOT EXISTS core;
SET search_path = core, pg_temp;

CREATE OR REPLACE FUNCTION core.set_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$ BEGIN NEW.updated_at := clock_timestamp(); RETURN NEW; END $$;

CREATE OR REPLACE FUNCTION core.forbid_modify() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'Таблица % только для добавления (append-only)', TG_TABLE_NAME
    USING ERRCODE = 'insufficient_privilege';
END $$;

-- =====================================================================
-- A. КЛИЕНТЫ, СЧЕТА, КОНТРАГЕНТЫ
-- =====================================================================

CREATE TABLE IF NOT EXISTS core.countries (
  code  smallint PRIMARY KEY,            -- ISO 3166-1 numeric («номер страны»)
  iso2  char(2)  NOT NULL UNIQUE,
  name  text     NOT NULL
);

-- ---- Человек (клиент банка — ИП) -------------------------------------
CREATE TABLE IF NOT EXISTS core.persons (
  person_id        uuid PRIMARY KEY DEFAULT gen_random_uuid(),   -- суррогатный ключ
  full_name        text     NOT NULL CHECK (btrim(full_name) <> ''),
  birth_year       smallint NOT NULL CHECK (birth_year BETWEEN 1900 AND 2008),  -- 18+ на 2026 г.
  country_code     smallint NOT NULL DEFAULT 112 REFERENCES core.countries(code),
  passport_number  text     NOT NULL UNIQUE CHECK (passport_number ~ '^[A-Z0-9]{6,12}$'),
  unp              text     UNIQUE CHECK (unp ~ '^[0-9A-Z]{9}$'),            -- УНП ИП (синтетический)
  is_bank_resident boolean  NOT NULL DEFAULT false,   -- является ли резидентом банка
  is_active        boolean  NOT NULL DEFAULT true,    -- активен / неактивен аккаунт
  is_verified      boolean  NOT NULL DEFAULT false,   -- верификация (KYC) пройдена
  verified_at      timestamptz,
  phone            text     NOT NULL CHECK (phone ~ '^\+[0-9]{10,15}$'),     -- для подтверждения операций
  is_synthetic     boolean  NOT NULL DEFAULT true,    -- маркер п. 5.1.1 ТЗ
  created_at       timestamptz NOT NULL DEFAULT clock_timestamp(),
  updated_at       timestamptz NOT NULL DEFAULT clock_timestamp(),
  CHECK (NOT is_verified OR verified_at IS NOT NULL)
);

-- Профиль бизнеса: нужен для налогов, юр. вопросов и персональных рекомендаций
CREATE TABLE IF NOT EXISTS core.business_profiles (
  person_id        uuid PRIMARY KEY REFERENCES core.persons(person_id),
  tax_regime       text NOT NULL CHECK (tax_regime IN ('usn','general','single_tax','other')),
  vat_payer        boolean NOT NULL DEFAULT false,
  activity         text,                         -- вид деятельности
  registered_at    date,
  employees_count  int NOT NULL DEFAULT 0 CHECK (employees_count >= 0)
);

-- ---- Счета (баланс живёт здесь: у человека может быть несколько счетов) ----
-- Полный IBAN НЕ хранится: только маска. Сам IBAN — в БД bank_vault по тому же account_id.
CREATE TABLE IF NOT EXISTS core.accounts (
  account_id   uuid PRIMARY KEY,                -- = iban_vault.ibans.account_id
  person_id    uuid NOT NULL REFERENCES core.persons(person_id),
  currency     char(3) NOT NULL DEFAULT 'BYN',
  balance      numeric(15,2) NOT NULL DEFAULT 0 CHECK (balance >= 0),
  iban_masked  text NOT NULL,
  status       text NOT NULL DEFAULT 'open' CHECK (status IN ('open','blocked','closed')),
  is_primary   boolean NOT NULL DEFAULT false,
  opened_at    timestamptz NOT NULL DEFAULT clock_timestamp(),
  updated_at   timestamptz NOT NULL DEFAULT clock_timestamp(),
  UNIQUE (account_id, person_id)
);
CREATE UNIQUE INDEX IF NOT EXISTS ux_accounts_one_primary ON core.accounts (person_id) WHERE is_primary;

-- ---- Справочник контрагентов ------------------------------------------
CREATE TABLE IF NOT EXISTS core.counterparties (
  counterparty_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kind            text NOT NULL CHECK (kind IN ('legal_entity','sole_proprietor','individual','budget')),
  name            text NOT NULL,
  unp             text CHECK (unp ~ '^[0-9A-Z]{9}$'),
  country_code    smallint NOT NULL DEFAULT 112 REFERENCES core.countries(code),
  person_id       uuid REFERENCES core.persons(person_id),   -- если контрагент сам клиент банка
  category        text CHECK (category IN ('supplier','customer','landlord','budget','employee','other')),
  risk_flag       text NOT NULL DEFAULT 'none' CHECK (risk_flag IN ('none','watch','blocked')),
  first_seen_at   date,
  notes           text,
  created_at      timestamptz NOT NULL DEFAULT clock_timestamp(),
  updated_at      timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX IF NOT EXISTS ix_counterparties_name ON core.counterparties (lower(name));
CREATE INDEX IF NOT EXISTS ix_counterparties_unp  ON core.counterparties (unp);

CREATE TABLE IF NOT EXISTS core.counterparty_accounts (
  counterparty_account_id uuid PRIMARY KEY,                 -- = iban_vault.ibans.account_id
  counterparty_id         uuid NOT NULL REFERENCES core.counterparties(counterparty_id),
  iban_masked             text NOT NULL,
  bank_name               text,
  is_default              boolean NOT NULL DEFAULT true,
  UNIQUE (counterparty_account_id, counterparty_id)
);

-- =====================================================================
-- C (часть 1). АГЕНТ: сессии, запуски, источники знаний
--   (создаются до переводов, т.к. переводы ссылаются на run_id)
-- =====================================================================

CREATE TABLE IF NOT EXISTS core.chat_sessions (
  session_id     uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id      uuid NOT NULL REFERENCES core.persons(person_id),
  channel        text NOT NULL DEFAULT 'text' CHECK (channel IN ('text','voice')),
  state          jsonb NOT NULL DEFAULT '{}'::jsonb,   -- контекст между репликами (уточнения, «последняя найденная операция»)
  started_at     timestamptz NOT NULL DEFAULT clock_timestamp(),
  last_active_at timestamptz NOT NULL DEFAULT clock_timestamp()
);

-- Внешние источники, на которые ссылается агент (n8n/юриспруденция РБ, kartoteka.by, mock API)
CREATE TABLE IF NOT EXISTS core.knowledge_sources (
  source_id    uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  source_type  text NOT NULL CHECK (source_type IN ('legal_rb','kartoteka_by','bank_api','calculation','other')),
  title        text NOT NULL,
  url          text,
  document_ref text,                                  -- «статья/пункт/номер документа»
  fetched_via  text NOT NULL CHECK (fetched_via IN ('n8n','scraper','mock_api','manual')),
  fetched_at   timestamptz NOT NULL DEFAULT clock_timestamp(),
  valid_until  timestamptz,
  content_hash text,
  excerpt      text,
  payload      jsonb
);
CREATE INDEX IF NOT EXISTS ix_sources_type ON core.knowledge_sources (source_type, fetched_at DESC);

-- Один запуск = один запрос пользователя к агенту
CREATE TABLE IF NOT EXISTS core.agent_runs (
  run_id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id     uuid NOT NULL REFERENCES core.chat_sessions(session_id),
  person_id      uuid NOT NULL REFERENCES core.persons(person_id),
  user_query     text NOT NULL,
  intent         text NOT NULL DEFAULT 'other' CHECK (intent IN (
                   'payment_repeat','payment_new','transaction_search','forecast','smart_search',
                   'legal_question','antifraud','document','competitor_info','recommendation',
                   'clarification','other')),
  status         text NOT NULL DEFAULT 'running' CHECK (status IN (
                   'running','awaiting_clarification','awaiting_confirmation','completed','failed','cancelled')),
  llm_model      text,
  llm_location   text NOT NULL DEFAULT 'local' CHECK (llm_location IN ('local','private_contour')), -- п. 5.1.2 ТЗ
  final_answer   text,
  result         jsonb,                              -- структурный результат (цифры прогноза и т.п.)
  error_code     text,
  error_message  text,
  started_at     timestamptz NOT NULL DEFAULT clock_timestamp(),
  finished_at    timestamptz,
  CHECK (status NOT IN ('completed','failed','cancelled') OR finished_at IS NOT NULL)
);
CREATE INDEX IF NOT EXISTS ix_runs_person ON core.agent_runs (person_id, started_at DESC);

CREATE TABLE IF NOT EXISTS core.chat_messages (
  message_id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  session_id          uuid NOT NULL REFERENCES core.chat_sessions(session_id),
  run_id              uuid REFERENCES core.agent_runs(run_id),
  role                text NOT NULL CHECK (role IN ('user','assistant','system')),
  content             text NOT NULL,
  content_type        text NOT NULL DEFAULT 'text' CHECK (content_type IN ('text','voice_transcript')),
  disclaimer_appended boolean NOT NULL DEFAULT false,   -- п. 8 вашего списка: отказ от ответственности
  created_at          timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX IF NOT EXISTS ix_messages_session ON core.chat_messages (session_id, created_at);

-- Шаги агента = «путь, который выполнила нейронка». Каждый шаг: что вызвали, что получили,
-- факт это или допущение, из какого шага взяты входные данные.
CREATE TABLE IF NOT EXISTS core.agent_steps (
  step_id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  run_id          uuid NOT NULL REFERENCES core.agent_runs(run_id),
  step_no         int  NOT NULL CHECK (step_no > 0),
  step_type       text NOT NULL CHECK (step_type IN (
                    'validation','clarification','api_call','calculation','assumption','legal_lookup',
                    'web_parse','llm_reasoning','fraud_check','confirmation_request','confirmation_result',
                    'error_handling')),
  tool_name       text,                              -- эндпоинт / функция / n8n-workflow
  request         jsonb,
  response        jsonb,
  http_status     int,
  status          text NOT NULL DEFAULT 'ok' CHECK (status IN ('ok','empty','error','skipped')),
  error_message   text,
  description     text NOT NULL,                     -- человекочитаемо, для показа пользователю
  is_assumption   boolean NOT NULL DEFAULT false,    -- false = факт из данных, true = допущение
  depends_on_step int,                               -- результат какого шага использован
  source_id       uuid REFERENCES core.knowledge_sources(source_id),
  started_at      timestamptz NOT NULL DEFAULT clock_timestamp(),
  duration_ms     int CHECK (duration_ms >= 0),
  UNIQUE (run_id, step_no),
  CHECK (depends_on_step IS NULL OR depends_on_step < step_no),
  CHECK (step_type <> 'api_call' OR tool_name IS NOT NULL),
  FOREIGN KEY (run_id, depends_on_step) REFERENCES core.agent_steps (run_id, step_no)
);

-- =====================================================================
-- B. ПЕРЕВОДЫ, ПОДТВЕРЖДЕНИЯ, АНТИФРОД
-- =====================================================================

-- Один клиент ↔ один контрагент. ФИО и паспорта сторон НЕ дублируются, а берутся
-- через JOIN (см. v_transfers_full) — так нет рассинхрона и меньше PII в таблице.
CREATE TABLE IF NOT EXISTS core.transfers (
  transfer_id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  idempotency_key         text UNIQUE,                       -- защита от двойной отправки
  person_id               uuid NOT NULL REFERENCES core.persons(person_id),   -- клиент банка
  own_account_id          uuid NOT NULL,
  direction               text NOT NULL CHECK (direction IN ('out','in')),    -- out: клиент платит; in: клиенту платят
  counterparty_id         uuid NOT NULL REFERENCES core.counterparties(counterparty_id),
  counterparty_account_id uuid NOT NULL,
  amount                  numeric(15,2) NOT NULL CHECK (amount > 0),          -- отрицательная/нулевая сумма невозможна
  currency                char(3) NOT NULL DEFAULT 'BYN',
  purpose                 text NOT NULL CHECK (btrim(purpose) <> ''),         -- назначение платежа
  category                text CHECK (category IN ('supplier','customer','rent','salary','tax','social','other')),
  status                  text NOT NULL DEFAULT 'draft' CHECK (status IN (
                            'draft','pending_confirmation','confirmed','executed',
                            'declined','expired','blocked','failed')),
  error_code              text,
  error_message           text,
  based_on_transfer_id    uuid REFERENCES core.transfers(transfer_id),        -- «повтори последний платёж»
  run_id                  uuid REFERENCES core.agent_runs(run_id),            -- какой запуск агента создал
  created_at              timestamptz NOT NULL DEFAULT clock_timestamp(),
  confirmation_requested_at timestamptz,
  confirmation_expires_at   timestamptz,
  executed_at             timestamptz,
  updated_at              timestamptz NOT NULL DEFAULT clock_timestamp(),
  FOREIGN KEY (own_account_id, person_id) REFERENCES core.accounts (account_id, person_id),
  FOREIGN KEY (counterparty_account_id, counterparty_id)
      REFERENCES core.counterparty_accounts (counterparty_account_id, counterparty_id),
  CHECK (status <> 'executed' OR executed_at IS NOT NULL),
  -- «если не одобрена — ошибка»: у любого не доведённого до конца перевода есть код причины
  CHECK (status NOT IN ('declined','expired','blocked','failed') OR error_code IS NOT NULL),
  CHECK (status NOT IN ('pending_confirmation','confirmed') OR confirmation_expires_at IS NOT NULL OR direction = 'in')
);
CREATE INDEX IF NOT EXISTS ix_transfers_person_time ON core.transfers (person_id, created_at DESC);
CREATE INDEX IF NOT EXISTS ix_transfers_person_cp   ON core.transfers (person_id, counterparty_id, executed_at DESC);
CREATE INDEX IF NOT EXISTS ix_transfers_pending     ON core.transfers (confirmation_expires_at) WHERE status = 'pending_confirmation';

-- Факт подтверждения (п. 3.1 ТЗ: «фиксируется в структурированном логе»). Append-only.
CREATE TABLE IF NOT EXISTS core.transfer_confirmations (
  confirmation_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  transfer_id     uuid NOT NULL UNIQUE REFERENCES core.transfers(transfer_id),  -- одно финальное решение
  decision        text NOT NULL CHECK (decision IN ('confirmed','declined','timeout')),
  channel         text NOT NULL CHECK (channel IN ('chat','sms_otp','app_push')),
  user_reply      text,                                  -- дословно: «да» / «нет»
  otp_verified    boolean NOT NULL DEFAULT false,        -- код из SMS на phone клиента
  shown_snapshot  jsonb NOT NULL,                        -- что именно было показано до «да»
  run_id          uuid REFERENCES core.agent_runs(run_id),
  requested_at    timestamptz NOT NULL,
  decided_at      timestamptz NOT NULL DEFAULT clock_timestamp(),
  CHECK (decision <> 'confirmed' OR shown_snapshot ?& ARRAY['amount','recipient','purpose']),   -- полные реквизиты
  CHECK (decision <> 'confirmed' OR channel <> 'sms_otp' OR otp_verified)
);

-- Правила антифрода (настраиваются без релиза) и результаты проверок
CREATE TABLE IF NOT EXISTS core.fraud_rules (
  rule_code   text PRIMARY KEY,
  description text NOT NULL,
  weight      int  NOT NULL CHECK (weight BETWEEN 0 AND 100),
  params      jsonb NOT NULL DEFAULT '{}'::jsonb,
  is_active   boolean NOT NULL DEFAULT true
);

CREATE TABLE IF NOT EXISTS core.fraud_checks (
  check_id        uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  transfer_id     uuid NOT NULL REFERENCES core.transfers(transfer_id),
  risk_score      numeric(5,2) NOT NULL CHECK (risk_score BETWEEN 0 AND 100),
  decision        text NOT NULL CHECK (decision IN ('allow','review','block')),
  triggered_rules jsonb NOT NULL DEFAULT '[]'::jsonb,
  explanation     text NOT NULL,
  model_version   text NOT NULL DEFAULT 'rules-v1',   -- сюда же можно писать версию ML-модели
  run_id          uuid REFERENCES core.agent_runs(run_id),
  checked_at      timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX IF NOT EXISTS ix_fraud_transfer ON core.fraud_checks (transfer_id, checked_at DESC);

-- =====================================================================
-- C (часть 2). СТРУКТУРНЫЙ АУДИТ-ЛОГ (п. 3.2 ТЗ) — append-only
-- =====================================================================
CREATE TABLE IF NOT EXISTS core.audit_log (
  event_id    bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  event_time  timestamptz NOT NULL DEFAULT clock_timestamp(),
  event_type  text NOT NULL,                 -- transfer.created, transfer.status_changed, transfer.confirmation, fraud.check, agent.step ...
  actor_type  text NOT NULL DEFAULT 'system' CHECK (actor_type IN ('user','agent','system','antifraud')),
  severity    text NOT NULL DEFAULT 'info' CHECK (severity IN ('info','warning','error')),
  person_id   uuid,
  run_id      uuid,
  step_id     bigint,
  transfer_id uuid,
  payload     jsonb NOT NULL DEFAULT '{}'::jsonb
);
CREATE INDEX IF NOT EXISTS ix_audit_time     ON core.audit_log (event_time DESC);
CREATE INDEX IF NOT EXISTS ix_audit_transfer ON core.audit_log (transfer_id) WHERE transfer_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_audit_run      ON core.audit_log (run_id)      WHERE run_id IS NOT NULL;

CREATE OR REPLACE FUNCTION core.log_event(
  p_type text, p_person uuid DEFAULT NULL, p_run uuid DEFAULT NULL, p_transfer uuid DEFAULT NULL,
  p_step bigint DEFAULT NULL, p_severity text DEFAULT 'info', p_payload jsonb DEFAULT '{}'::jsonb
) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = core, pg_temp AS $$
BEGIN
  INSERT INTO core.audit_log (event_type, actor_type, severity, person_id, run_id, transfer_id, step_id, payload)
  VALUES (p_type,
          CASE WHEN current_setting('app.actor', true) IN ('user','agent','system','antifraud')
               THEN current_setting('app.actor', true) ELSE 'system' END,
          p_severity, p_person, p_run, p_transfer, p_step, p_payload);
END $$;

-- =====================================================================
-- D1. ЗАЩИТА ПЛАТЕЖЕЙ: триггеры-стражи
-- =====================================================================

-- Машина состояний перевода + «нельзя без подтверждения»
CREATE OR REPLACE FUNCTION core.trg_transfers_guard() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE v_dec text;
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.direction = 'out' AND NEW.status <> 'draft' THEN
      RAISE EXCEPTION 'Исходящий перевод создаётся только как draft (получено: %)', NEW.status
        USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.direction = 'in' AND NEW.status <> 'executed' THEN
      RAISE EXCEPTION 'Входящее поступление записывается только как executed' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
  END IF;

  -- UPDATE
  IF NEW.direction <> OLD.direction THEN
    RAISE EXCEPTION 'Направление перевода менять нельзя' USING ERRCODE = 'check_violation';
  END IF;
  IF OLD.status IN ('executed','declined','expired','blocked','failed') THEN
    RAISE EXCEPTION 'Перевод в статусе % изменять нельзя', OLD.status USING ERRCODE = 'check_violation';
  END IF;

  IF NEW.status <> OLD.status AND NOT ((OLD.status, NEW.status) IN (
        ('draft','pending_confirmation'), ('draft','blocked'),
        ('pending_confirmation','confirmed'), ('pending_confirmation','declined'),
        ('pending_confirmation','expired'),  ('pending_confirmation','blocked'),
        ('confirmed','executed'), ('confirmed','failed'), ('confirmed','blocked'))) THEN
    RAISE EXCEPTION 'Недопустимый переход статуса: % -> %', OLD.status, NEW.status
      USING ERRCODE = 'check_violation';
  END IF;

  -- После выхода из draft реквизиты «заморожены»: пользователь подтверждает ровно то, что видел
  IF OLD.status <> 'draft' AND
     (NEW.amount, NEW.currency, NEW.counterparty_id, NEW.counterparty_account_id,
      NEW.own_account_id, NEW.person_id, NEW.purpose)
     IS DISTINCT FROM
     (OLD.amount, OLD.currency, OLD.counterparty_id, OLD.counterparty_account_id,
      OLD.own_account_id, OLD.person_id, OLD.purpose) THEN
    RAISE EXCEPTION 'Реквизиты перевода менять после подготовки черновика нельзя' USING ERRCODE = 'check_violation';
  END IF;

  -- Антифрод до запроса подтверждения
  IF NEW.status = 'pending_confirmation' AND OLD.status <> 'pending_confirmation' THEN
    SELECT decision INTO v_dec FROM core.fraud_checks
     WHERE transfer_id = NEW.transfer_id ORDER BY checked_at DESC, check_id LIMIT 1;
    IF v_dec IS NULL OR v_dec = 'block' THEN
      RAISE EXCEPTION 'Нельзя запросить подтверждение: антифрод-проверка % ', coalesce(v_dec, 'не выполнена')
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;

  -- Подтверждение обязательно для confirmed и executed
  IF NEW.status IN ('confirmed','executed') AND NEW.status <> OLD.status THEN
    IF NOT EXISTS (SELECT 1 FROM core.transfer_confirmations
                    WHERE transfer_id = NEW.transfer_id AND decision = 'confirmed') THEN
      RAISE EXCEPTION 'Платёж без явного подтверждения клиента запрещён (transfer %)', NEW.transfer_id
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_transfers_a_guard ON core.transfers;
CREATE TRIGGER trg_transfers_a_guard BEFORE INSERT OR UPDATE ON core.transfers
  FOR EACH ROW EXECUTE FUNCTION core.trg_transfers_guard();

-- Подтверждение принимается только для перевода, ждущего подтверждения, и не позже срока
CREATE OR REPLACE FUNCTION core.trg_confirmations_before() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE t core.transfers;
BEGIN
  SELECT * INTO t FROM core.transfers WHERE transfer_id = NEW.transfer_id FOR UPDATE;
  IF t.status <> 'pending_confirmation' THEN
    RAISE EXCEPTION 'Подтверждение возможно только для перевода в статусе pending_confirmation (сейчас: %)', t.status
      USING ERRCODE = 'check_violation';
  END IF;
  IF NEW.decision = 'confirmed' AND NEW.decided_at > t.confirmation_expires_at THEN
    RAISE EXCEPTION 'Время подтверждения истекло — подготовьте новый черновик' USING ERRCODE = 'check_violation';
  END IF;
  NEW.requested_at := t.confirmation_requested_at;
  RETURN NEW;
END $$;

-- Решение клиента переводит перевод в нужный статус
CREATE OR REPLACE FUNCTION core.trg_confirmations_apply() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE core.transfers SET
    status        = CASE NEW.decision WHEN 'confirmed' THEN 'confirmed'
                                      WHEN 'declined'  THEN 'declined' ELSE 'expired' END,
    error_code    = CASE NEW.decision WHEN 'confirmed' THEN NULL
                                      WHEN 'declined'  THEN 'USER_DECLINED' ELSE 'CONFIRMATION_TIMEOUT' END,
    error_message = CASE NEW.decision WHEN 'confirmed' THEN NULL
                                      WHEN 'declined'  THEN 'Клиент отклонил платёж'
                                      ELSE 'Подтверждение не получено в срок — платёж не отправлен' END
  WHERE transfer_id = NEW.transfer_id;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS trg_conf_a_audit ON core.transfer_confirmations;
DROP TRIGGER IF EXISTS trg_conf_before  ON core.transfer_confirmations;
DROP TRIGGER IF EXISTS trg_conf_b_apply ON core.transfer_confirmations;
DROP TRIGGER IF EXISTS trg_conf_ro      ON core.transfer_confirmations;
DROP TRIGGER IF EXISTS trg_conf_ro_trunc ON core.transfer_confirmations;
CREATE TRIGGER trg_conf_before BEFORE INSERT ON core.transfer_confirmations
  FOR EACH ROW EXECUTE FUNCTION core.trg_confirmations_before();
CREATE TRIGGER trg_conf_b_apply AFTER INSERT ON core.transfer_confirmations
  FOR EACH ROW EXECUTE FUNCTION core.trg_confirmations_apply();
CREATE TRIGGER trg_conf_ro BEFORE UPDATE OR DELETE ON core.transfer_confirmations
  FOR EACH ROW EXECUTE FUNCTION core.forbid_modify();
CREATE TRIGGER trg_conf_ro_trunc BEFORE TRUNCATE ON core.transfer_confirmations
  FOR EACH STATEMENT EXECUTE FUNCTION core.forbid_modify();

-- Append-only: аудит-лог и результаты антифрода
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['audit_log','fraud_checks'] LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS trg_%s_ro ON core.%I', t, t);
    EXECUTE format('CREATE TRIGGER trg_%s_ro BEFORE UPDATE OR DELETE ON core.%I
                    FOR EACH ROW EXECUTE FUNCTION core.forbid_modify()', t, t);
    EXECUTE format('DROP TRIGGER IF EXISTS trg_%s_ro_trunc ON core.%I', t, t);
    EXECUTE format('CREATE TRIGGER trg_%s_ro_trunc BEFORE TRUNCATE ON core.%I
                    FOR EACH STATEMENT EXECUTE FUNCTION core.forbid_modify()', t, t);
  END LOOP;
END $$;

-- updated_at
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['persons','accounts','counterparties','transfers'] LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS trg_%s_b_updated ON core.%I', t, t);
    EXECUTE format('CREATE TRIGGER trg_%s_b_updated BEFORE UPDATE ON core.%I
                    FOR EACH ROW EXECUTE FUNCTION core.set_updated_at()', t, t);
  END LOOP;
END $$;

-- ---- Автоматическая запись событий в audit_log -----------------------
CREATE OR REPLACE FUNCTION core.trg_audit_transfers() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    PERFORM core.log_event('transfer.created', NEW.person_id, NEW.run_id, NEW.transfer_id, NULL, 'info',
      jsonb_build_object('direction', NEW.direction, 'status', NEW.status, 'amount', NEW.amount,
                         'currency', NEW.currency, 'counterparty_id', NEW.counterparty_id,
                         'based_on_transfer_id', NEW.based_on_transfer_id));
  ELSIF NEW.status <> OLD.status THEN
    PERFORM core.log_event('transfer.status_changed', NEW.person_id, NEW.run_id, NEW.transfer_id, NULL,
      CASE WHEN NEW.status IN ('blocked','failed') THEN 'warning' ELSE 'info' END,
      jsonb_build_object('from', OLD.status, 'to', NEW.status, 'amount', NEW.amount,
                         'error_code', NEW.error_code, 'error_message', NEW.error_message));
  END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_transfers_c_audit ON core.transfers;
CREATE TRIGGER trg_transfers_c_audit AFTER INSERT OR UPDATE ON core.transfers
  FOR EACH ROW EXECUTE FUNCTION core.trg_audit_transfers();

CREATE OR REPLACE FUNCTION core.trg_audit_confirmations() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_person uuid;
BEGIN
  SELECT person_id INTO v_person FROM core.transfers WHERE transfer_id = NEW.transfer_id;
  PERFORM core.log_event('transfer.confirmation', v_person, NEW.run_id, NEW.transfer_id, NULL,
    CASE WHEN NEW.decision = 'confirmed' THEN 'info' ELSE 'warning' END,
    jsonb_build_object('decision', NEW.decision, 'channel', NEW.channel, 'user_reply', NEW.user_reply,
                       'otp_verified', NEW.otp_verified, 'shown', NEW.shown_snapshot));
  RETURN NEW;
END $$;
CREATE TRIGGER trg_conf_a_audit BEFORE INSERT ON core.transfer_confirmations
  FOR EACH ROW EXECUTE FUNCTION core.trg_audit_confirmations();

CREATE OR REPLACE FUNCTION core.trg_audit_fraud() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_person uuid;
BEGIN
  SELECT person_id INTO v_person FROM core.transfers WHERE transfer_id = NEW.transfer_id;
  PERFORM core.log_event('fraud.check', v_person, NEW.run_id, NEW.transfer_id, NULL,
    CASE NEW.decision WHEN 'allow' THEN 'info' ELSE 'warning' END,
    jsonb_build_object('score', NEW.risk_score, 'decision', NEW.decision,
                       'rules', NEW.triggered_rules, 'model', NEW.model_version));
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_fraud_c_audit ON core.fraud_checks;
CREATE TRIGGER trg_fraud_c_audit AFTER INSERT ON core.fraud_checks
  FOR EACH ROW EXECUTE FUNCTION core.trg_audit_fraud();

CREATE OR REPLACE FUNCTION core.trg_audit_steps() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v_person uuid;
BEGIN
  SELECT person_id INTO v_person FROM core.agent_runs WHERE run_id = NEW.run_id;
  PERFORM core.log_event('agent.step', v_person, NEW.run_id, NULL, NEW.step_id,
    CASE NEW.status WHEN 'error' THEN 'error' ELSE 'info' END,
    jsonb_build_object('step_no', NEW.step_no, 'step_type', NEW.step_type, 'tool', NEW.tool_name,
                       'status', NEW.status, 'http_status', NEW.http_status,
                       'duration_ms', NEW.duration_ms, 'is_assumption', NEW.is_assumption,
                       'error', NEW.error_message));
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_steps_audit ON core.agent_steps;
CREATE TRIGGER trg_steps_audit AFTER INSERT ON core.agent_steps
  FOR EACH ROW EXECUTE FUNCTION core.trg_audit_steps();

-- =====================================================================
-- D2. АНТИФРОД: базовые правила (ML-модель может писать в fraud_checks так же)
-- =====================================================================
-- Пороги: score >= 70 → block, >= 40 → review (платёж возможен, но клиенту показывается предупреждение).
CREATE OR REPLACE FUNCTION core.fn_fraud_check(p_transfer_id uuid, p_run_id uuid DEFAULT NULL)
RETURNS core.fraud_checks LANGUAGE plpgsql SECURITY DEFINER SET search_path = core, pg_temp AS $$
DECLARE
  t core.transfers; cp core.counterparties; r record; res core.fraud_checks;
  v_hit boolean; v_detail text; v_score numeric := 0; v_hits jsonb := '[]'::jsonb;
  v_avg numeric; v_n int; v_ref timestamptz; v_hour int; v_decision text; v_expl text;
BEGIN
  SELECT * INTO t FROM core.transfers WHERE transfer_id = p_transfer_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Перевод % не найден', p_transfer_id; END IF;
  SELECT * INTO cp FROM core.counterparties WHERE counterparty_id = t.counterparty_id;
  v_ref := t.created_at;

  FOR r IN SELECT * FROM core.fraud_rules WHERE is_active ORDER BY rule_code LOOP
    v_hit := false; v_detail := NULL;

    IF r.rule_code = 'NEW_COUNTERPARTY' THEN
      v_hit := NOT EXISTS (SELECT 1 FROM core.transfers x
                            WHERE x.person_id = t.person_id AND x.counterparty_id = t.counterparty_id
                              AND x.direction = 'out' AND x.status = 'executed' AND x.transfer_id <> t.transfer_id);
      IF v_hit THEN v_detail := 'ранее платежей этому получателю не было'; END IF;

    ELSIF r.rule_code = 'AMOUNT_ANOMALY' THEN
      SELECT avg(x.amount), count(*) INTO v_avg, v_n FROM core.transfers x
       WHERE x.person_id = t.person_id AND x.direction = 'out' AND x.status = 'executed'
         AND x.executed_at < v_ref
         AND x.executed_at >= v_ref - make_interval(days => (r.params->>'lookback_days')::int);
      v_hit := v_n >= (r.params->>'min_history')::int
               AND t.amount > v_avg * (r.params->>'multiplier')::numeric;
      IF v_hit THEN
        v_detail := format('сумма %s при среднем платеже %s за %s дн.', t.amount, round(v_avg, 2), r.params->>'lookback_days');
      END IF;

    ELSIF r.rule_code = 'NIGHT_TIME' THEN
      v_hour := extract(hour FROM v_ref AT TIME ZONE 'Europe/Minsk')::int;
      v_hit := v_hour >= (r.params->>'from_hour')::int OR v_hour < (r.params->>'to_hour')::int;
      IF v_hit THEN v_detail := format('время операции %s:00 (Минск)', v_hour); END IF;

    ELSIF r.rule_code = 'VELOCITY' THEN
      SELECT count(*) INTO v_n FROM core.transfers x
       WHERE x.person_id = t.person_id AND x.direction = 'out'
         AND x.status NOT IN ('declined','expired','blocked')
         AND x.created_at BETWEEN v_ref - make_interval(mins => (r.params->>'window_minutes')::int) AND v_ref;
      v_hit := v_n >= (r.params->>'max_count')::int;
      IF v_hit THEN v_detail := format('%s платежей за %s мин.', v_n, r.params->>'window_minutes'); END IF;

    ELSIF r.rule_code = 'WATCHLIST_COUNTERPARTY' THEN
      v_hit := cp.risk_flag = 'watch';
      IF v_hit THEN v_detail := cp.name; END IF;

    ELSIF r.rule_code = 'BLOCKED_COUNTERPARTY' THEN
      v_hit := cp.risk_flag = 'blocked';
      IF v_hit THEN v_detail := cp.name; END IF;
    END IF;

    IF v_hit THEN
      v_score := v_score + r.weight;
      v_hits := v_hits || jsonb_build_object('rule_code', r.rule_code, 'weight', r.weight,
                                             'description', r.description, 'detail', v_detail);
    END IF;
  END LOOP;

  v_score := LEAST(v_score, 100);
  v_decision := CASE WHEN v_score >= 70 THEN 'block' WHEN v_score >= 40 THEN 'review' ELSE 'allow' END;
  v_expl := CASE WHEN jsonb_array_length(v_hits) = 0 THEN 'Аномалий не обнаружено'
                 ELSE 'Сработали правила: ' || (SELECT string_agg(h->>'description' ||
                        coalesce(' (' || (h->>'detail') || ')', ''), '; ') FROM jsonb_array_elements(v_hits) h) END;

  INSERT INTO core.fraud_checks (transfer_id, risk_score, decision, triggered_rules, explanation, run_id)
  VALUES (p_transfer_id, v_score, v_decision, v_hits, v_expl, p_run_id)
  RETURNING * INTO res;
  RETURN res;
END $$;

-- =====================================================================
-- D3. ЖИЗНЕННЫЙ ЦИКЛ ПЛАТЕЖА (единственный разрешённый путь)
--   1) агент создаёт draft (INSERT)
--   2) fn_request_confirmation — проверки клиента/счёта + антифрод → pending_confirmation
--   3) сервис подтверждения (НЕ LLM) вызывает fn_record_confirmation после «да»/«нет»
--   4) fn_execute_transfer — только из статуса confirmed
--   Параметр p_at — только для загрузки исторических данных/тестов; в проде не передавать.
-- =====================================================================
CREATE OR REPLACE FUNCTION core.fn_request_confirmation(
  p_transfer_id uuid, p_ttl interval DEFAULT interval '5 minutes',
  p_run_id uuid DEFAULT NULL, p_at timestamptz DEFAULT clock_timestamp()
) RETURNS core.transfers LANGUAGE plpgsql SECURITY DEFINER SET search_path = core, pg_temp AS $$
DECLARE
  t core.transfers; p core.persons; a core.accounts; f core.fraud_checks;
  v_code text; v_msg text;
BEGIN
  SELECT * INTO t FROM core.transfers WHERE transfer_id = p_transfer_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Перевод % не найден', p_transfer_id; END IF;
  IF t.direction <> 'out' OR t.status <> 'draft' THEN
    RAISE EXCEPTION 'Подтверждение запрашивается только для исходящего черновика (статус: %)', t.status;
  END IF;
  SELECT * INTO p FROM core.persons  WHERE person_id  = t.person_id;
  SELECT * INTO a FROM core.accounts WHERE account_id = t.own_account_id;

  IF NOT p.is_active THEN
    v_code := 'CLIENT_INACTIVE';      v_msg := 'Аккаунт клиента неактивен';
  ELSIF NOT p.is_verified THEN
    v_code := 'CLIENT_NOT_VERIFIED';  v_msg := 'Верификация клиента не пройдена — платежи недоступны';
  ELSIF a.status <> 'open' THEN
    v_code := 'ACCOUNT_NOT_OPEN';     v_msg := 'Счёт списания не активен';
  ELSE
    f := core.fn_fraud_check(p_transfer_id, p_run_id);
    IF f.decision = 'block' THEN
      v_code := 'FRAUD_BLOCK';        v_msg := f.explanation;
    END IF;
  END IF;

  IF v_code IS NOT NULL THEN
    UPDATE core.transfers SET status = 'blocked', error_code = v_code, error_message = v_msg
     WHERE transfer_id = p_transfer_id RETURNING * INTO t;
    RETURN t;
  END IF;

  UPDATE core.transfers SET status = 'pending_confirmation',
         confirmation_requested_at = p_at, confirmation_expires_at = p_at + p_ttl
   WHERE transfer_id = p_transfer_id RETURNING * INTO t;
  RETURN t;
END $$;

CREATE OR REPLACE FUNCTION core.fn_record_confirmation(
  p_transfer_id uuid, p_decision text, p_channel text DEFAULT 'chat',
  p_user_reply text DEFAULT NULL, p_otp_verified boolean DEFAULT false,
  p_run_id uuid DEFAULT NULL, p_at timestamptz DEFAULT clock_timestamp()
) RETURNS core.transfer_confirmations LANGUAGE plpgsql SECURITY DEFINER SET search_path = core, pg_temp AS $$
DECLARE
  t core.transfers; c core.counterparties; ca core.counterparty_accounts; a core.accounts;
  f core.fraud_checks; res core.transfer_confirmations;
BEGIN
  SELECT * INTO t  FROM core.transfers WHERE transfer_id = p_transfer_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'Перевод % не найден', p_transfer_id; END IF;
  SELECT * INTO c  FROM core.counterparties        WHERE counterparty_id = t.counterparty_id;
  SELECT * INTO ca FROM core.counterparty_accounts WHERE counterparty_account_id = t.counterparty_account_id;
  SELECT * INTO a  FROM core.accounts              WHERE account_id = t.own_account_id;
  SELECT * INTO f  FROM core.fraud_checks WHERE transfer_id = p_transfer_id ORDER BY checked_at DESC LIMIT 1;

  INSERT INTO core.transfer_confirmations
    (transfer_id, decision, channel, user_reply, otp_verified, run_id, requested_at, decided_at, shown_snapshot)
  VALUES (p_transfer_id, p_decision, p_channel, p_user_reply, p_otp_verified, p_run_id,
          coalesce(t.confirmation_requested_at, p_at), p_at,
          jsonb_build_object(
            'amount', t.amount, 'currency', t.currency,
            'recipient', c.name, 'recipient_unp', c.unp,
            'recipient_iban_masked', ca.iban_masked, 'from_iban_masked', a.iban_masked,
            'purpose', t.purpose,
            'fraud_decision', f.decision, 'fraud_explanation', f.explanation))
  RETURNING * INTO res;
  RETURN res;
END $$;

CREATE OR REPLACE FUNCTION core.fn_execute_transfer(
  p_transfer_id uuid, p_run_id uuid DEFAULT NULL, p_at timestamptz DEFAULT clock_timestamp()
) RETURNS core.transfers LANGUAGE plpgsql SECURITY DEFINER SET search_path = core, pg_temp AS $$
DECLARE t core.transfers; a core.accounts;
BEGIN
  SELECT * INTO t FROM core.transfers WHERE transfer_id = p_transfer_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Перевод % не найден', p_transfer_id; END IF;
  IF t.status <> 'confirmed' THEN
    RAISE EXCEPTION 'Исполнить можно только подтверждённый перевод (статус: %)', t.status
      USING ERRCODE = 'check_violation';
  END IF;
  SELECT * INTO a FROM core.accounts WHERE account_id = t.own_account_id FOR UPDATE;

  IF a.status <> 'open' THEN
    UPDATE core.transfers SET status = 'failed', error_code = 'ACCOUNT_NOT_OPEN',
           error_message = 'Счёт списания не активен' WHERE transfer_id = t.transfer_id RETURNING * INTO t;
  ELSIF a.balance < t.amount THEN
    UPDATE core.transfers SET status = 'failed', error_code = 'INSUFFICIENT_FUNDS',
           error_message = format('Недостаточно средств: баланс %s, сумма платежа %s', a.balance, t.amount)
     WHERE transfer_id = t.transfer_id RETURNING * INTO t;
  ELSE
    UPDATE core.accounts SET balance = balance - t.amount WHERE account_id = a.account_id;
    UPDATE core.transfers SET status = 'executed', executed_at = p_at
     WHERE transfer_id = t.transfer_id RETURNING * INTO t;
  END IF;
  RETURN t;
END $$;

-- Сбой внешнего API (например, 500) после подтверждения
CREATE OR REPLACE FUNCTION core.fn_mark_failed(p_transfer_id uuid, p_code text, p_message text)
RETURNS core.transfers LANGUAGE plpgsql SECURITY DEFINER SET search_path = core, pg_temp AS $$
DECLARE t core.transfers;
BEGIN
  UPDATE core.transfers SET status = 'failed', error_code = p_code, error_message = p_message
   WHERE transfer_id = p_transfer_id RETURNING * INTO t;
  RETURN t;
END $$;

-- «Молчание = нет»: просроченные подтверждения → expired + запись о факте
CREATE OR REPLACE FUNCTION core.fn_expire_pending(p_now timestamptz DEFAULT clock_timestamp())
RETURNS int LANGUAGE plpgsql SECURITY DEFINER SET search_path = core, pg_temp AS $$
DECLARE r record; n int := 0;
BEGIN
  FOR r IN SELECT transfer_id FROM core.transfers
            WHERE status = 'pending_confirmation' AND confirmation_expires_at <= p_now LOOP
    PERFORM core.fn_record_confirmation(r.transfer_id, 'timeout', 'chat', NULL, false, NULL, p_now);
    n := n + 1;
  END LOOP;
  RETURN n;
END $$;

-- =====================================================================
-- D4. РЕГУЛЯРНЫЕ ПЛАТЕЖИ, НАПОМИНАНИЯ, ПРОГНОЗ (функции ИИ №2, №7)
-- =====================================================================
CREATE TABLE IF NOT EXISTS core.scheduled_payments (
  sp_id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id           uuid NOT NULL REFERENCES core.persons(person_id),
  counterparty_id     uuid REFERENCES core.counterparties(counterparty_id),
  direction           text NOT NULL CHECK (direction IN ('out','in')),
  kind                text NOT NULL CHECK (kind IN ('rent','salary','tax','social','supplier','customer','loan','subscription','other')),
  title               text NOT NULL,
  amount              numeric(15,2) NOT NULL CHECK (amount > 0),
  is_amount_estimated boolean NOT NULL DEFAULT false,   -- true = допущение, а не факт
  frequency           text NOT NULL CHECK (frequency IN ('once','weekly','monthly','quarterly','yearly')),
  next_due_date       date NOT NULL,
  end_date            date,
  source              text NOT NULL DEFAULT 'user' CHECK (source IN ('user','agent','history_detected')),
  is_active           boolean NOT NULL DEFAULT true,
  created_at          timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX IF NOT EXISTS ix_sched_person ON core.scheduled_payments (person_id, next_due_date) WHERE is_active;

CREATE TABLE IF NOT EXISTS core.reminders (
  reminder_id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id   uuid NOT NULL REFERENCES core.persons(person_id),
  sp_id       uuid REFERENCES core.scheduled_payments(sp_id),
  kind        text NOT NULL CHECK (kind IN ('payment_due','tax_due','low_balance','recommendation','custom')),
  title       text NOT NULL,
  message     text,
  remind_at   timestamptz NOT NULL,
  status      text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','sent','done','dismissed')),
  created_by  text NOT NULL DEFAULT 'agent' CHECK (created_by IN ('agent','system','user')),
  run_id      uuid REFERENCES core.agent_runs(run_id),
  created_at  timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX IF NOT EXISTS ix_reminders_due ON core.reminders (remind_at) WHERE status = 'pending';

-- Развёртка ожидаемых поступлений/списаний до даты
CREATE OR REPLACE FUNCTION core.fn_upcoming_cashflow(p_person_id uuid, p_until date)
RETURNS TABLE (due_date date, direction text, kind text, title text, counterparty_name text,
               amount numeric, is_estimated boolean, sp_id uuid)
LANGUAGE sql STABLE AS $$
  SELECT d::date, sp.direction, sp.kind, sp.title, c.name, sp.amount, sp.is_amount_estimated, sp.sp_id
    FROM core.scheduled_payments sp
    LEFT JOIN core.counterparties c ON c.counterparty_id = sp.counterparty_id
    CROSS JOIN LATERAL generate_series(
        sp.next_due_date::timestamp,
        CASE WHEN sp.frequency = 'once' THEN sp.next_due_date::timestamp ELSE p_until::timestamp END,
        CASE sp.frequency WHEN 'weekly' THEN interval '1 week' WHEN 'monthly' THEN interval '1 month'
                          WHEN 'quarterly' THEN interval '3 months' WHEN 'yearly' THEN interval '1 year'
                          ELSE interval '1 day' END) AS d
   WHERE sp.person_id = p_person_id AND sp.is_active
     AND d::date >= current_date AND d::date <= p_until
     AND (sp.end_date IS NULL OR d::date <= sp.end_date)
   ORDER BY 1, 2
$$;

-- Прогноз: «хватит, потому что баланс X, поступления Y, списания Z» (п. 2.1 №5 ТЗ)
CREATE OR REPLACE FUNCTION core.fn_forecast_balance(p_person_id uuid, p_until date)
RETURNS TABLE (balance_now numeric, expected_in numeric, expected_out numeric, projected_balance numeric,
               estimated_in numeric, estimated_out numeric, items_count int)
LANGUAGE sql STABLE AS $$
  WITH b AS (SELECT coalesce(sum(balance), 0) AS bal FROM core.accounts
              WHERE person_id = p_person_id AND status = 'open' AND currency = 'BYN'),
       cf AS (SELECT * FROM core.fn_upcoming_cashflow(p_person_id, p_until))
  SELECT b.bal,
         coalesce(sum(cf.amount) FILTER (WHERE cf.direction = 'in'), 0),
         coalesce(sum(cf.amount) FILTER (WHERE cf.direction = 'out'), 0),
         b.bal + coalesce(sum(cf.amount) FILTER (WHERE cf.direction = 'in'), 0)
               - coalesce(sum(cf.amount) FILTER (WHERE cf.direction = 'out'), 0),
         coalesce(sum(cf.amount) FILTER (WHERE cf.direction = 'in'  AND cf.is_estimated), 0),  -- часть «в»-цифр, которая допущение
         coalesce(sum(cf.amount) FILTER (WHERE cf.direction = 'out' AND cf.is_estimated), 0),
         count(cf.sp_id)::int
    FROM b LEFT JOIN cf ON true
   GROUP BY b.bal
$$;

-- Умный поиск транзакций (п. 2.1 №3 ТЗ): конкретные операции + источник
CREATE OR REPLACE FUNCTION core.fn_find_transactions(
  p_person_id uuid, p_counterparty text DEFAULT NULL, p_from date DEFAULT NULL, p_to date DEFAULT NULL,
  p_direction text DEFAULT NULL, p_only_executed boolean DEFAULT true, p_limit int DEFAULT 20
) RETURNS TABLE (transfer_id uuid, op_time timestamptz, direction text, counterparty_name text,
                 counterparty_account_id uuid, amount numeric, currency char(3), purpose text,
                 status text, source_ref text)
LANGUAGE sql STABLE AS $$
  SELECT t.transfer_id, coalesce(t.executed_at, t.created_at), t.direction, c.name,
         t.counterparty_account_id, t.amount, t.currency, t.purpose, t.status,
         'core.transfers:' || t.transfer_id
    FROM core.transfers t
    JOIN core.counterparties c ON c.counterparty_id = t.counterparty_id
   WHERE t.person_id = p_person_id
     AND (p_counterparty IS NULL OR c.name ILIKE '%' || p_counterparty || '%' OR c.unp = p_counterparty)
     AND (p_from IS NULL OR coalesce(t.executed_at, t.created_at) >= p_from)
     AND (p_to   IS NULL OR coalesce(t.executed_at, t.created_at) <  p_to + 1)
     AND (p_direction IS NULL OR t.direction = p_direction)
     AND (NOT p_only_executed OR t.status = 'executed')
   ORDER BY coalesce(t.executed_at, t.created_at) DESC
   LIMIT greatest(p_limit, 1)
$$;

-- =====================================================================
-- E. ДОКУМЕНТЫ, ЗНАНИЯ (n8n / юриспруденция РБ), КОНКУРЕНТЫ (kartoteka.by)
-- =====================================================================
CREATE TABLE IF NOT EXISTS core.document_templates (
  template_id  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  code         text NOT NULL UNIQUE,
  title        text NOT NULL,
  doc_type     text NOT NULL CHECK (doc_type IN ('payment_order','contract','act','invoice','salary_statement','letter','other')),
  body         text NOT NULL,                  -- шаблон с плейсхолдерами {{field}}
  protocol_ref text,                           -- по какому протоколу/стандарту оформлять
  version      int NOT NULL DEFAULT 1,
  is_active    boolean NOT NULL DEFAULT true
);

CREATE TABLE IF NOT EXISTS core.documents (
  document_id     uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  person_id       uuid NOT NULL REFERENCES core.persons(person_id),
  template_id     uuid REFERENCES core.document_templates(template_id),
  counterparty_id uuid REFERENCES core.counterparties(counterparty_id),
  transfer_id     uuid REFERENCES core.transfers(transfer_id),
  run_id          uuid REFERENCES core.agent_runs(run_id),
  title           text NOT NULL,
  content         text NOT NULL,
  status          text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','confirmed','issued')),
  confirmed_at    timestamptz,
  created_at      timestamptz NOT NULL DEFAULT clock_timestamp(),
  CHECK (status = 'draft' OR confirmed_at IS NOT NULL)      -- документ «выпускается» только после подтверждения
);

-- Данные о конкурентах (парсинг kartoteka.by). Только публичные сведения о юрлицах;
-- данные клиентов банка в парсер не передаются.
CREATE TABLE IF NOT EXISTS core.competitors (
  competitor_id     uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name              text NOT NULL,
  unp               text UNIQUE CHECK (unp ~ '^[0-9A-Z]{9}$'),
  kartoteka_url     text,
  activity          text,
  status            text,
  registration_date date,
  data              jsonb NOT NULL DEFAULT '{}'::jsonb,
  source_id         uuid REFERENCES core.knowledge_sources(source_id),
  parsed_at         timestamptz NOT NULL DEFAULT clock_timestamp()
);

-- Шаблонные тексты интерфейса (отказ от ответственности — после КАЖДОГО ответа)
CREATE TABLE IF NOT EXISTS core.ui_texts (
  code text PRIMARY KEY,
  text text NOT NULL
);

-- =====================================================================
-- ПРЕДСТАВЛЕНИЯ
-- =====================================================================

-- Ваша «Таблица переводы» в виде, который вы описали: ФИО и паспорта обеих сторон,
-- сумма, время, одобрена/нет, ошибка, IBAN (маскированные; полный — только в bank_vault).
-- Содержит паспорта → только для аудита/антифрода, агенту НЕ выдаётся.
CREATE OR REPLACE VIEW core.v_transfers_full AS
SELECT t.transfer_id,
       t.created_at                              AS created_at,
       t.executed_at,
       t.direction,
       CASE t.direction WHEN 'out' THEN p.full_name        ELSE c.name END               AS sender_name,
       CASE t.direction WHEN 'out' THEN c.name             ELSE p.full_name END          AS receiver_name,
       CASE t.direction WHEN 'out' THEN p.passport_number  ELSE cp.passport_number END   AS sender_passport,
       CASE t.direction WHEN 'out' THEN cp.passport_number ELSE p.passport_number END    AS receiver_passport,
       CASE t.direction WHEN 'out' THEN a.iban_masked      ELSE ca.iban_masked END       AS sender_iban_masked,
       CASE t.direction WHEN 'out' THEN ca.iban_masked     ELSE a.iban_masked END        AS receiver_iban_masked,
       t.amount, t.currency, t.purpose, t.status,
       (tc.decision = 'confirmed')               AS is_approved,       -- одобрена клиентом
       t.error_code, t.error_message
  FROM core.transfers t
  JOIN core.persons p               ON p.person_id = t.person_id
  JOIN core.accounts a              ON a.account_id = t.own_account_id
  JOIN core.counterparties c        ON c.counterparty_id = t.counterparty_id
  JOIN core.counterparty_accounts ca ON ca.counterparty_account_id = t.counterparty_account_id
  LEFT JOIN core.persons cp         ON cp.person_id = c.person_id
  LEFT JOIN core.transfer_confirmations tc ON tc.transfer_id = t.transfer_id;

-- Путь агента для показа пользователю (п. 8 вашего списка; п. 2.1 №7 ТЗ)
CREATE OR REPLACE VIEW core.v_run_trace AS
SELECT s.run_id, s.step_no, s.step_type, s.tool_name, s.description,
       s.status, s.http_status,
       CASE WHEN s.is_assumption THEN 'допущение' ELSE 'факт' END AS fact_or_assumption,
       s.depends_on_step, ks.title AS source_title, ks.url AS source_url, s.started_at
  FROM core.agent_steps s
  LEFT JOIN core.knowledge_sources ks ON ks.source_id = s.source_id;

CREATE OR REPLACE VIEW core.v_person_balance AS
SELECT person_id, count(*) AS accounts_count,
       coalesce(sum(balance) FILTER (WHERE status = 'open' AND currency = 'BYN'), 0) AS balance_byn
  FROM core.accounts GROUP BY person_id;

-- =====================================================================
-- КОММЕНТАРИИ
-- =====================================================================
COMMENT ON TABLE core.persons IS 'Клиенты банка (ИП). Паспорт — уникальный атрибут, но НЕ первичный ключ и не дублируется в iban_vault.';
COMMENT ON COLUMN core.persons.country_code IS 'Номер страны, ISO 3166-1 numeric (112 = Беларусь)';
COMMENT ON COLUMN core.persons.phone IS 'Телефон для SMS-подтверждения операций';
COMMENT ON TABLE core.accounts IS 'Счета и баланс. Полного IBAN здесь нет — он в bank_vault.iban_vault.ibans по account_id.';
COMMENT ON TABLE core.transfers IS 'Переводы/поступления. Исходящий не может стать executed без записи в transfer_confirmations (триггер).';
COMMENT ON TABLE core.transfer_confirmations IS 'Факт подтверждения/отказа/молчания клиента. Append-only. shown_snapshot — что клиент видел до «да».';
COMMENT ON TABLE core.agent_steps IS 'Путь агента: вызовы API, расчёты, допущения. Основа ответа на «почему ты так решил?».';
COMMENT ON TABLE core.audit_log IS 'Структурный аудит-лог (не транскрипт диалога). Append-only; заполняется триггерами.';
COMMENT ON VIEW  core.v_transfers_full IS 'Содержит паспортные данные — только аудит/антифрод, не для агента.';

-- =====================================================================
-- F. РОЛИ И ПРАВА
-- =====================================================================
REVOKE ALL ON SCHEMA core FROM PUBLIC;
GRANT USAGE ON SCHEMA core TO app_agent, app_confirm;

-- app_agent: инструменты ИИ. Читает данные, создаёт черновики, пишет шаги/сообщения.
-- НЕ видит passport_number, НЕ может менять статус перевода, НЕ может подтвердить платёж.
GRANT SELECT ON core.countries, core.business_profiles, core.accounts, core.counterparties,
      core.counterparty_accounts, core.transfers, core.fraud_rules, core.fraud_checks,
      core.transfer_confirmations, core.scheduled_payments, core.reminders, core.documents,
      core.document_templates, core.competitors, core.knowledge_sources, core.ui_texts,
      core.chat_sessions, core.chat_messages, core.agent_runs, core.agent_steps, core.audit_log,
      core.v_run_trace, core.v_person_balance TO app_agent;
GRANT SELECT (person_id, full_name, birth_year, country_code, unp, is_bank_resident, is_active,
              is_verified, verified_at, phone, is_synthetic, created_at, updated_at)
      ON core.persons TO app_agent;
GRANT INSERT ON core.chat_sessions, core.chat_messages, core.agent_runs, core.agent_steps,
      core.knowledge_sources, core.competitors, core.documents, core.reminders,
      core.scheduled_payments, core.transfers TO app_agent;
GRANT UPDATE ON core.chat_sessions, core.agent_runs, core.documents, core.reminders,
      core.scheduled_payments, core.competitors TO app_agent;
GRANT UPDATE (amount, purpose, category, counterparty_id, counterparty_account_id)
      ON core.transfers TO app_agent;                       -- правка только черновика (триггер)
GRANT EXECUTE ON FUNCTION core.fn_find_transactions(uuid, text, date, date, text, boolean, int),
      core.fn_upcoming_cashflow(uuid, date), core.fn_forecast_balance(uuid, date),
      core.fn_fraud_check(uuid, uuid), core.fn_request_confirmation(uuid, interval, uuid, timestamptz)
      TO app_agent;

-- app_confirm: сервис подтверждения и исполнения (отдельный от LLM процесс).
GRANT SELECT ON ALL TABLES IN SCHEMA core TO app_confirm;
REVOKE SELECT ON core.v_transfers_full FROM app_confirm;
GRANT EXECUTE ON FUNCTION core.fn_record_confirmation(uuid, text, text, text, boolean, uuid, timestamptz),
      core.fn_execute_transfer(uuid, uuid, timestamptz), core.fn_mark_failed(uuid, text, text),
      core.fn_expire_pending(timestamptz) TO app_confirm;
REVOKE EXECUTE ON FUNCTION core.fn_record_confirmation(uuid, text, text, text, boolean, uuid, timestamptz),
      core.fn_execute_transfer(uuid, uuid, timestamptz), core.fn_mark_failed(uuid, text, text),
      core.fn_expire_pending(timestamptz) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION core.fn_request_confirmation(uuid, interval, uuid, timestamptz),
      core.fn_fraud_check(uuid, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION core.fn_request_confirmation(uuid, interval, uuid, timestamptz),
      core.fn_fraud_check(uuid, uuid) TO app_confirm;

-- =====================================================================
-- СИНТЕТИЧЕСКИЕ ДАННЫЕ
-- =====================================================================
INSERT INTO core.countries (code, iso2, name) VALUES
  (112,'BY','Беларусь'),(643,'RU','Россия'),(398,'KZ','Казахстан'),(804,'UA','Украина'),
  (616,'PL','Польша'),(440,'LT','Литва'),(428,'LV','Латвия'),(156,'CN','Китай')
ON CONFLICT DO NOTHING;

INSERT INTO core.persons (person_id, full_name, birth_year, country_code, passport_number, unp,
                          is_bank_resident, is_active, is_verified, verified_at, phone) VALUES
  ('a0000000-0000-4000-8000-000000000001','Иванов Пётр Сергеевич',   1988,112,'MP0000001','190000001',true, true,true, '2026-01-15 10:00+03','+375290000001'),
  ('a0000000-0000-4000-8000-000000000002','Кравец Анна Викторовна',  1993,112,'MP0000002','190000002',true, true,true, '2026-03-02 12:30+03','+375330000002'),
  ('a0000000-0000-4000-8000-000000000003','Новик Дмитрий Олегович',  1999,643,'KH0000003','190000003',false,true,false,NULL,                 '+375440000003')
ON CONFLICT DO NOTHING;

INSERT INTO core.business_profiles (person_id, tax_regime, vat_payer, activity, registered_at, employees_count) VALUES
  ('a0000000-0000-4000-8000-000000000001','usn',        false,'Оптовая торговля стройматериалами','2022-04-11',1),
  ('a0000000-0000-4000-8000-000000000002','usn',        false,'Услуги дизайна интерьеров',        '2024-09-02',0),
  ('a0000000-0000-4000-8000-000000000003','single_tax', false,'Услуги перевозки',                 '2026-02-20',0)
ON CONFLICT DO NOTHING;

INSERT INTO core.accounts (account_id, person_id, balance, iban_masked, is_primary) VALUES
  ('b0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000001', 1000000, 'BY00'||repeat('•',20)||'0001', true),
  ('b0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000002', 1000000, 'BY00'||repeat('•',20)||'0002', true),
  ('b0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000003', 150,     'BY00'||repeat('•',20)||'0003', true)
ON CONFLICT DO NOTHING;   -- 1 000 000 — временный «стартовый» баланс, перед историей; итог выставляется ниже

INSERT INTO core.counterparties (counterparty_id, kind, name, unp, category, risk_flag, first_seen_at, notes) VALUES
  ('c0000000-0000-4000-8000-000000000001','legal_entity','ООО «Альфа»',                         '100000001','supplier','none', '2022-05-01','Поставщик материалов, договор №12'),
  ('c0000000-0000-4000-8000-000000000002','legal_entity','ЗАО «Бета-Логистик»',                 '100000002','customer','none', '2023-01-10','Постоянный заказчик, договор №45'),
  ('c0000000-0000-4000-8000-000000000003','legal_entity','ОДО «Гамма Офис»',                    '100000003','landlord','none', '2022-04-20','Аренда офиса'),
  ('c0000000-0000-4000-8000-000000000004','budget',      'Бюджет (налоговые платежи, синтетика)','100000004','budget',  'none', NULL,        'Синтетический получатель налогов'),
  ('c0000000-0000-4000-8000-000000000005','budget',      'Фонд соцзащиты (синтетика)',          '100000005','budget',  'none', NULL,        'Синтетический получатель взносов'),
  ('c0000000-0000-4000-8000-000000000006','legal_entity','ЧУП «Дельта-Сервис»',                 '100000006','customer','none', '2023-06-01','Заказчик'),
  ('c0000000-0000-4000-8000-000000000007','individual',  'Сидорова Мария Ивановна',             NULL,       'employee','none', '2024-02-01','Сотрудник (зарплата)'),
  ('c0000000-0000-4000-8000-000000000008','legal_entity','ООО «Омега-Трейд»',                   '100000099','other',   'watch','2026-11-20','В синтетическом списке наблюдения (для демо антифрода)')
ON CONFLICT DO NOTHING;

INSERT INTO core.counterparty_accounts (counterparty_account_id, counterparty_id, iban_masked, bank_name)
SELECT ('d0000000-0000-4000-8000-00000000000' || n)::uuid,
       ('c0000000-0000-4000-8000-00000000000' || n)::uuid,
       'BY00' || repeat('•', 20) || lpad((100 + n)::text, 4, '0'),
       'Синтетический банк'
  FROM generate_series(1, 8) n
ON CONFLICT DO NOTHING;

INSERT INTO core.fraud_rules (rule_code, description, weight, params) VALUES
  ('NEW_COUNTERPARTY',       'Новый получатель (ранее платежей не было)',       25, '{}'),
  ('AMOUNT_ANOMALY',         'Сумма значительно выше обычных платежей клиента', 35, '{"multiplier":5,"lookback_days":90,"min_history":3}'),
  ('NIGHT_TIME',             'Операция в ночное время',                         15, '{"from_hour":23,"to_hour":6}'),
  ('VELOCITY',               'Необычно много платежей за короткое время',       25, '{"window_minutes":60,"max_count":5}'),
  ('WATCHLIST_COUNTERPARTY', 'Получатель в списке наблюдения',                  40, '{}'),
  ('BLOCKED_COUNTERPARTY',   'Получатель заблокирован',                        100, '{}')
ON CONFLICT DO NOTHING;

INSERT INTO core.ui_texts (code, text) VALUES
  ('DISCLAIMER_GENERAL','Ответ подготовлен ИИ-ассистентом и носит информационный характер. Банк и сервис не несут ответственности за решения, принятые на его основании. Ниже указан путь, которым ассистент пришёл к ответу — проверьте шаги и источники.'),
  ('DISCLAIMER_LEGAL','Это не юридическая консультация. Перед принятием решения сверьтесь с актуальной редакцией законодательства Республики Беларусь или обратитесь к юристу.'),
  ('DRAFT_NOTICE','Черновик платежа подготовлен. Подтвердите отправку.')
ON CONFLICT DO NOTHING;

INSERT INTO core.document_templates (code, title, doc_type, body, protocol_ref) VALUES
  ('PAYMENT_ORDER','Платёжное поручение','payment_order',
   E'ПЛАТЁЖНОЕ ПОРУЧЕНИЕ № {{number}} от {{date}}\nПлательщик: {{payer_name}}, УНП {{payer_unp}}\nПолучатель: {{recipient_name}}, УНП {{recipient_unp}}\nСумма: {{amount}} {{currency}}\nНазначение платежа: {{purpose}}',
   'Оформляется по внутреннему регламенту платёжных документов банка (синтетический пример)'),
  ('ACT_SERVICES','Акт выполненных работ (услуг)','act',
   E'АКТ № {{number}} от {{date}}\nИсполнитель: {{payer_name}}\nЗаказчик: {{recipient_name}}\nУслуги: {{service}}\nСтоимость: {{amount}} {{currency}}',
   'Структура акта — по типовой форме (синтетический пример)'),
  ('SALARY_STATEMENT','Ведомость на выплату заработной платы','salary_statement',
   E'ВЕДОМОСТЬ № {{number}} за {{period}}\nРаботодатель: {{payer_name}}\nСотрудник: {{recipient_name}}\nК выплате: {{amount}} {{currency}}',
   'Типовая форма (синтетический пример); юридические ограничения проверять через legal_lookup'),
  ('CONTRACT_SUPPLY','Договор поставки (черновик)','contract',
   E'ДОГОВОР ПОСТАВКИ № {{number}} от {{date}}\nПоставщик: {{recipient_name}}\nПокупатель: {{payer_name}}\nПредмет: {{subject}}\nЦена: {{amount}} {{currency}}',
   'Типовая структура; перед подписанием — проверка юристом')
ON CONFLICT DO NOTHING;

-- Регулярные платежи клиента №1 (основа для прогноза и напоминаний)
INSERT INTO core.scheduled_payments (sp_id, person_id, counterparty_id, direction, kind, title, amount, is_amount_estimated, frequency, next_due_date, source) VALUES
  ('e0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000003','out','rent',    'Аренда офиса',                 1200.00,false,'monthly','2026-12-03','user'),
  ('e0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000002','in', 'customer','Оплата от ЗАО «Бета-Логистик»',8500.00,true, 'monthly','2026-12-05','history_detected'),
  ('e0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001','out','supplier','Оплата ООО «Альфа» за материалы',2800.00,true,'monthly','2026-12-10','history_detected'),
  ('e0000000-0000-4000-8000-000000000004','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000005','out','social',  'Взносы в фонд соцзащиты',       640.00,false,'monthly','2026-12-15','user'),
  ('e0000000-0000-4000-8000-000000000005','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000006','in', 'customer','Оплата от ЧУП «Дельта-Сервис»',4300.00,true, 'monthly','2026-12-15','history_detected'),
  ('e0000000-0000-4000-8000-000000000006','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000004','out','tax',     'Налоговый платёж',              950.00,true, 'monthly','2026-12-22','agent'),
  ('e0000000-0000-4000-8000-000000000007','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000007','out','salary',  'Заработная плата Сидоровой М.И.',1800.00,false,'monthly','2026-12-28','user')
ON CONFLICT DO NOTHING;

DO $rem$
BEGIN
  IF EXISTS (SELECT 1 FROM core.reminders) THEN RETURN; END IF;
  INSERT INTO core.reminders (person_id, sp_id, kind, title, message, remind_at, created_by) VALUES
    ('a0000000-0000-4000-8000-000000000001','e0000000-0000-4000-8000-000000000001','payment_due','Аренда офиса — 3 декабря',
     'Списание 1200.00 BYN в пользу ОДО «Гамма Офис». На счёте достаточно средств.','2026-12-02 09:00+03','system'),
    ('a0000000-0000-4000-8000-000000000001','e0000000-0000-4000-8000-000000000006','tax_due','Налоговый платёж — 22 декабря',
     'Ориентировочная сумма 950.00 BYN рассчитана по предыдущим периодам (допущение).','2026-12-19 09:00+03','agent');
END $rem$;

-- ---- Исторические операции за август–ноябрь 2026 ----------------------
-- Исходящие проходят ПОЛНЫЙ путь: draft → антифрод → подтверждение → исполнение,
-- поэтому у каждого есть запись о подтверждении и события в audit_log.
CREATE TEMP TABLE _seed_tpl (
  person uuid, acct uuid, dir text, cp uuid, cp_acct uuid, day int, base numeric,
  vary boolean, purpose_fmt text, category text
);
INSERT INTO _seed_tpl VALUES
 -- клиент №1
 ('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','in', 'c0000000-0000-4000-8000-000000000002','d0000000-0000-4000-8000-000000000002', 5, 8500,true, 'Оплата по договору №45 за услуги за %s','customer'),
 ('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','in', 'c0000000-0000-4000-8000-000000000006','d0000000-0000-4000-8000-000000000006',15, 4300,false,'Оплата по счёту за услуги за %s','customer'),
 ('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','out','c0000000-0000-4000-8000-000000000003','d0000000-0000-4000-8000-000000000003', 3, 1200,false,'Аренда офиса за %s','rent'),
 ('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','out','c0000000-0000-4000-8000-000000000001','d0000000-0000-4000-8000-000000000001',10, 2800,true, 'Оплата за материалы по договору №12 (%s)','supplier'),
 ('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','out','c0000000-0000-4000-8000-000000000005','d0000000-0000-4000-8000-000000000005',15,  640,false,'Взносы в фонд соцзащиты за %s','social'),
 ('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','out','c0000000-0000-4000-8000-000000000004','d0000000-0000-4000-8000-000000000004',22,  950,false,'Налоговый платёж за %s','tax'),
 ('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','out','c0000000-0000-4000-8000-000000000007','d0000000-0000-4000-8000-000000000007',28, 1800,false,'Заработная плата за %s','salary'),
 -- клиент №2
 ('a0000000-0000-4000-8000-000000000002','b0000000-0000-4000-8000-000000000002','in', 'c0000000-0000-4000-8000-000000000006','d0000000-0000-4000-8000-000000000006',12, 2100,true, 'Оплата дизайн-проекта за %s','customer'),
 ('a0000000-0000-4000-8000-000000000002','b0000000-0000-4000-8000-000000000002','out','c0000000-0000-4000-8000-000000000003','d0000000-0000-4000-8000-000000000003', 3,  450,false,'Аренда рабочего места за %s','rent'),
 ('a0000000-0000-4000-8000-000000000002','b0000000-0000-4000-8000-000000000002','out','c0000000-0000-4000-8000-000000000004','d0000000-0000-4000-8000-000000000004',22,  120,false,'Налоговый платёж за %s','tax');

DO $seed$
DECLARE
  tpl record; m date; ts timestamptz; amt numeric; v_id uuid; v_purpose text;
BEGIN
  IF EXISTS (SELECT 1 FROM core.transfers) THEN RETURN; END IF;   -- не дублировать при повторном запуске

  FOR m IN SELECT g::date FROM generate_series(date '2026-08-01', date '2026-11-01', interval '1 month') g LOOP
    FOR tpl IN SELECT * FROM _seed_tpl ORDER BY day LOOP
      ts  := ((m + (tpl.day - 1)) + time '10:15' + (tpl.day % 5) * interval '1 hour') AT TIME ZONE 'Europe/Minsk';
      amt := CASE WHEN tpl.vary
                  THEN round(tpl.base * (1 + (((extract(month FROM m)::int * 7 + tpl.day) % 9) - 4) / 100.0), 2)
                  ELSE tpl.base END;
      v_purpose := format(tpl.purpose_fmt, to_char(m, 'MM.YYYY'));

      IF tpl.dir = 'in' THEN
        INSERT INTO core.transfers (person_id, own_account_id, direction, counterparty_id, counterparty_account_id,
                                    amount, purpose, category, status, created_at, executed_at)
        VALUES (tpl.person, tpl.acct, 'in', tpl.cp, tpl.cp_acct, amt, v_purpose, tpl.category, 'executed', ts, ts);
      ELSE
        INSERT INTO core.transfers (person_id, own_account_id, direction, counterparty_id, counterparty_account_id,
                                    amount, purpose, category, created_at)
        VALUES (tpl.person, tpl.acct, 'out', tpl.cp, tpl.cp_acct, amt, v_purpose, tpl.category, ts)
        RETURNING transfer_id INTO v_id;
        PERFORM core.fn_request_confirmation(v_id, interval '5 minutes', NULL, ts);
        PERFORM core.fn_record_confirmation(v_id, 'confirmed', 'sms_otp', 'да', true, NULL, ts + interval '1 minute');
        PERFORM core.fn_execute_transfer(v_id, NULL, ts + interval '2 minutes');
      END IF;
    END LOOP;
  END LOOP;

  -- Итоговые балансы на дату среза (поступления в историю записаны напрямую, поэтому выставляем явно)
  UPDATE core.accounts SET balance = 18450.75 WHERE account_id = 'b0000000-0000-4000-8000-000000000001';
  UPDATE core.accounts SET balance =  3200.00 WHERE account_id = 'b0000000-0000-4000-8000-000000000002';
END $seed$;
DROP TABLE _seed_tpl;

-- ---- Демо-сценарий из ТЗ: «Повтори последний платёж ООО "Альфа"» ------
-- Агент нашёл платёж, подготовил черновик и ЖДЁТ подтверждения (ничего не отправлено).
DO $demo$
DECLARE
  v_sess uuid := 'f0000000-0000-4000-8000-000000000001';
  v_run  uuid := 'f1000000-0000-4000-8000-000000000001';
  last_t record; v_draft uuid; v_src uuid;
BEGIN
  IF EXISTS (SELECT 1 FROM core.agent_runs WHERE run_id = v_run) THEN RETURN; END IF;

  SELECT * INTO last_t FROM core.fn_find_transactions('a0000000-0000-4000-8000-000000000001', 'Альфа', NULL, NULL, 'out', true, 1);

  INSERT INTO core.chat_sessions (session_id, person_id) VALUES (v_sess, 'a0000000-0000-4000-8000-000000000001');
  INSERT INTO core.agent_runs (run_id, session_id, person_id, user_query, intent, status, llm_model)
  VALUES (v_run, v_sess, 'a0000000-0000-4000-8000-000000000001', 'Повтори последний платёж ООО «Альфа»',
          'payment_repeat', 'running', 'local-llm (demo)');
  INSERT INTO core.chat_messages (session_id, run_id, role, content)
  VALUES (v_sess, v_run, 'user', 'Повтори последний платёж ООО «Альфа»');

  INSERT INTO core.knowledge_sources (source_type, title, fetched_via, document_ref)
  VALUES ('bank_api', 'История операций клиента (mock API)', 'mock_api', 'GET /transactions')
  RETURNING source_id INTO v_src;

  INSERT INTO core.agent_steps (run_id, step_no, step_type, tool_name, request, response, http_status, status, description, depends_on_step, source_id, duration_ms) VALUES
   (v_run,1,'validation',NULL,NULL,NULL,NULL,'ok','Запрос понятен: нужно повторить платёж получателю «Альфа»; сумма и реквизиты будут взяты из последней операции.',NULL,NULL,12),
   (v_run,2,'api_call','GET /transactions?counterparty=Альфа&direction=out&limit=1',
      '{"counterparty":"Альфа","direction":"out","limit":1}'::jsonb,
      jsonb_build_object('transfer_id', last_t.transfer_id, 'amount', last_t.amount, 'purpose', last_t.purpose, 'op_time', last_t.op_time),
      200,'ok','Найден последний платёж ООО «Альфа»: '||last_t.amount||' BYN от '||to_char(last_t.op_time AT TIME ZONE 'Europe/Minsk','DD.MM.YYYY')||'.',NULL,v_src,48),
   (v_run,3,'calculation',NULL,NULL,NULL,NULL,'ok','Из найденной операции взяты получатель, счёт получателя, сумма и назначение платежа.',2,NULL,3);

  INSERT INTO core.transfers (person_id, own_account_id, direction, counterparty_id, counterparty_account_id,
                              amount, purpose, category, based_on_transfer_id, run_id)
  VALUES ('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','out',
          'c0000000-0000-4000-8000-000000000001', last_t.counterparty_account_id,
          last_t.amount, last_t.purpose, 'supplier', last_t.transfer_id, v_run)
  RETURNING transfer_id INTO v_draft;

  INSERT INTO core.agent_steps (run_id, step_no, step_type, tool_name, request, response, http_status, status, description, depends_on_step, duration_ms) VALUES
   (v_run,4,'api_call','POST /payments/draft',NULL,jsonb_build_object('transfer_id', v_draft),201,'ok','Сформирован черновик платежа (не отправлен).',3,35);

  PERFORM core.fn_request_confirmation(v_draft, interval '5 minutes', v_run);

  INSERT INTO core.agent_steps (run_id, step_no, step_type, description, status, depends_on_step) VALUES
   (v_run,5,'confirmation_request','Показаны сумма, получатель и назначение. Платёж будет отправлен только после явного «да».','ok',4);

  UPDATE core.agent_runs SET status = 'awaiting_confirmation',
         final_answer = (SELECT text FROM core.ui_texts WHERE code = 'DRAFT_NOTICE'),
         result = jsonb_build_object('draft_transfer_id', v_draft) WHERE run_id = v_run;
  INSERT INTO core.chat_messages (session_id, run_id, role, content, disclaimer_appended)
  VALUES (v_sess, v_run, 'assistant',
          'Черновик платежа подготовлен. Получатель: ООО «Альфа»; сумма: '||last_t.amount||' BYN; назначение: '||last_t.purpose||'. Подтвердите отправку (да/нет).'
          || E'\n\n' || (SELECT text FROM core.ui_texts WHERE code = 'DISCLAIMER_GENERAL'), true);
END $demo$;

-- Права на то, что создано выше (таблицы появились до GRANT, но на всякий случай):
GRANT SELECT ON core.v_run_trace, core.v_person_balance TO app_agent;

-- =====================================================================
-- SUPABASE: закрыть всё от публичного API и включить RLS
-- =====================================================================
REVOKE ALL ON SCHEMA core, iban_vault FROM anon, authenticated;
REVOKE ALL ON ALL TABLES    IN SCHEMA core, iban_vault FROM anon, authenticated;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA core, iban_vault FROM anon, authenticated;
DO $$
DECLARE r record;
BEGIN
  FOR r IN SELECT schemaname, tablename FROM pg_tables WHERE schemaname IN ('core','iban_vault') LOOP
    EXECUTE format('ALTER TABLE %I.%I ENABLE ROW LEVEL SECURITY', r.schemaname, r.tablename);
  END LOOP;
END $$;
-- Без политик RLS блокирует anon/authenticated полностью. Роль postgres и service_role
-- (secret key) обходят RLS, поэтому бэкенд работает через service_role / прямое подключение.
GRANT USAGE ON SCHEMA core, iban_vault TO service_role;
GRANT ALL ON ALL TABLES    IN SCHEMA core, iban_vault TO service_role;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA core, iban_vault TO service_role;
