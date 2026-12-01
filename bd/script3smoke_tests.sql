-- =====================================================================
--  03_smoke_tests.sql — проверка, что правила ТЗ реально держатся в БД
--  Запуск:  psql -U postgres -f 03_smoke_tests.sql
--  Всё выполняется в транзакциях с ROLLBACK — данные после теста не меняются.
--  При любом сбое печатается FAIL и скрипт останавливается.
-- =====================================================================
\set ON_ERROR_STOP on
\connect bank_core
\set ON_ERROR_STOP on

BEGIN;
SET LOCAL search_path = core, pg_temp;

CREATE FUNCTION pg_temp.ok(p_cond boolean, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF p_cond IS TRUE THEN RAISE NOTICE 'PASS  %', p_label;
  ELSE RAISE EXCEPTION 'FAIL  %', p_label; END IF;
END $$;

-- Ожидаем ошибку, текст которой содержит p_frag
CREATE FUNCTION pg_temp.fails(p_sql text, p_frag text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM ILIKE '%' || p_frag || '%' THEN
      RAISE NOTICE 'PASS  %  [%]', p_label, left(SQLERRM, 90);
      RETURN;
    END IF;
    RAISE EXCEPTION 'FAIL  % — другая ошибка: %', p_label, SQLERRM;
  END;
  RAISE EXCEPTION 'FAIL  % — ошибки не было', p_label;
END $$;

-- Черновик платежа клиента → контрагенту (реквизиты счёта берём из справочника)
CREATE FUNCTION pg_temp.mk_draft(p_person uuid, p_acct uuid, p_cp uuid, p_amount numeric,
                                 p_created timestamptz DEFAULT clock_timestamp()) RETURNS uuid
LANGUAGE plpgsql AS $$
DECLARE v uuid;
BEGIN
  INSERT INTO core.transfers (person_id, own_account_id, direction, counterparty_id, counterparty_account_id,
                              amount, purpose, created_at)
  SELECT p_person, p_acct, 'out', p_cp, ca.counterparty_account_id, p_amount, 'Тестовый платёж', p_created
    FROM core.counterparty_accounts ca WHERE ca.counterparty_id = p_cp
  RETURNING transfer_id INTO v;
  RETURN v;
END $$;

\echo '--- 1. Защита от платежа без подтверждения ---'
DO $$
DECLARE d uuid; t core.transfers;
BEGIN
  PERFORM pg_temp.fails($q$INSERT INTO core.transfers (person_id, own_account_id, direction, counterparty_id,
      counterparty_account_id, amount, purpose, status, executed_at)
      VALUES ('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','out',
              'c0000000-0000-4000-8000-000000000001','d0000000-0000-4000-8000-000000000001',100,'x','executed',now())$q$,
      'только как draft', 'исходящий нельзя создать сразу в executed');

  PERFORM pg_temp.fails($q$INSERT INTO core.transfers (person_id, own_account_id, direction, counterparty_id,
      counterparty_account_id, amount, purpose)
      VALUES ('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','out',
              'c0000000-0000-4000-8000-000000000001','d0000000-0000-4000-8000-000000000001',-50,'x')$q$,
      'amount', 'отрицательная сумма отклонена (п. 3.2 ТЗ, сценарий 4)');

  d := pg_temp.mk_draft('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001', 500);
  PERFORM pg_temp.fails(format('UPDATE core.transfers SET status=%L, executed_at=now() WHERE transfer_id=%L','executed',d),
      'Недопустимый переход', 'draft → executed напрямую запрещён');
  PERFORM pg_temp.fails(format('UPDATE core.transfers SET status=%L WHERE transfer_id=%L','pending_confirmation',d),
      'антифрод', 'pending без антифрод-проверки запрещён');
  PERFORM pg_temp.fails(format('SELECT core.fn_execute_transfer(%L)', d),
      'только подтверждённый', 'исполнить неподтверждённый нельзя');
END $$;

\echo '--- 2. Отказ клиента («нет»): ничего не уходит, факт записан ---'
DO $$
DECLARE d uuid; t core.transfers; bal0 numeric; bal1 numeric;
BEGIN
  SELECT balance INTO bal0 FROM core.accounts WHERE account_id = 'b0000000-0000-4000-8000-000000000001';
  d := pg_temp.mk_draft('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001', 500);
  t := core.fn_request_confirmation(d);
  PERFORM pg_temp.ok(t.status = 'pending_confirmation' AND t.confirmation_expires_at > t.confirmation_requested_at,
      'черновик ждёт подтверждения, срок задан');
  PERFORM pg_temp.fails(format('UPDATE core.transfers SET amount = 1 WHERE transfer_id = %L', d),
      'Реквизиты', 'после показа клиенту реквизиты менять нельзя');
  PERFORM core.fn_record_confirmation(d, 'declined', 'chat', 'нет');
  SELECT * INTO t FROM core.transfers WHERE transfer_id = d;
  SELECT balance INTO bal1 FROM core.accounts WHERE account_id = 'b0000000-0000-4000-8000-000000000001';
  PERFORM pg_temp.ok(t.status = 'declined' AND t.error_code = 'USER_DECLINED', 'на «нет» статус declined + код ошибки');
  PERFORM pg_temp.ok(bal0 = bal1, 'баланс не изменился');
  PERFORM pg_temp.fails(format('SELECT core.fn_execute_transfer(%L)', d), 'только подтверждённый', 'declined исполнить нельзя');
  PERFORM pg_temp.ok((SELECT count(*) FROM core.audit_log WHERE transfer_id = d AND event_type = 'transfer.confirmation') = 1,
      'факт отказа записан в audit_log');
END $$;

\echo '--- 3. Подтверждение («да»): полный путь до executed ---'
DO $$
DECLARE d uuid; t core.transfers; bal0 numeric; bal1 numeric; c core.transfer_confirmations;
BEGIN
  SELECT balance INTO bal0 FROM core.accounts WHERE account_id = 'b0000000-0000-4000-8000-000000000001';
  d := pg_temp.mk_draft('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001', 500);
  PERFORM core.fn_request_confirmation(d);

  PERFORM pg_temp.fails(format($q$SELECT core.fn_record_confirmation(%L,'confirmed','sms_otp','да',false)$q$, d),
      'check', 'SMS-канал: без проверенного кода подтверждение не принимается');
  PERFORM pg_temp.fails(format($q$INSERT INTO core.transfer_confirmations (transfer_id, decision, channel, shown_snapshot, requested_at)
                                  VALUES (%L,'confirmed','chat','{}'::jsonb, now())$q$, d),
      'check', 'подтверждение без полных реквизитов (сумма/получатель/назначение) невозможно');

  c := core.fn_record_confirmation(d, 'confirmed', 'sms_otp', 'да', true);
  PERFORM pg_temp.ok(c.shown_snapshot ?& ARRAY['amount','recipient','purpose','recipient_iban_masked'],
      'в подтверждении сохранён снимок показанных реквизитов');
  PERFORM pg_temp.ok((SELECT status FROM core.transfers WHERE transfer_id = d) = 'confirmed', 'статус confirmed');

  t := core.fn_execute_transfer(d);
  SELECT balance INTO bal1 FROM core.accounts WHERE account_id = 'b0000000-0000-4000-8000-000000000001';
  PERFORM pg_temp.ok(t.status = 'executed' AND t.executed_at IS NOT NULL, 'статус executed');
  PERFORM pg_temp.ok(bal0 - bal1 = 500, 'баланс уменьшился ровно на сумму платежа');
  PERFORM pg_temp.ok((SELECT count(*) FROM core.audit_log WHERE transfer_id = d) >= 5,
      'в audit_log цепочка событий: created, fraud.check, status_changed, confirmation...');
  PERFORM pg_temp.fails(format('SELECT core.fn_execute_transfer(%L)', d), 'только подтверждённый', 'повторное исполнение невозможно');
END $$;

\echo '--- 4. Молчание = нет ---'
DO $$
DECLARE d uuid; t core.transfers; n int;
BEGIN
  d := pg_temp.mk_draft('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001', 300);
  PERFORM core.fn_request_confirmation(d, interval '0 seconds');
  n := core.fn_expire_pending(clock_timestamp() + interval '1 second');
  SELECT * INTO t FROM core.transfers WHERE transfer_id = d;
  PERFORM pg_temp.ok(n >= 1 AND t.status = 'expired' AND t.error_code = 'CONFIRMATION_TIMEOUT', 'без ответа платёж expired');
  PERFORM pg_temp.ok((SELECT decision FROM core.transfer_confirmations WHERE transfer_id = d) = 'timeout', 'факт молчания зафиксирован');

  d := pg_temp.mk_draft('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001', 300);
  PERFORM core.fn_request_confirmation(d, interval '0 seconds');
  PERFORM pg_temp.fails(format($q$SELECT core.fn_record_confirmation(%L,'confirmed','chat','да',false,NULL,clock_timestamp()+interval '1 hour')$q$, d),
      'истекло', 'запоздалое «да» после срока не принимается');
END $$;

\echo '--- 5. Антифрод и проверки клиента ---'
DO $$
DECLARE d uuid; t core.transfers; f core.fraud_checks;
BEGIN
  -- новый получатель из списка наблюдения + сумма в разы выше обычной → блок
  d := pg_temp.mk_draft('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000008', 15000, timestamptz '2026-12-01 12:00+03');
  t := core.fn_request_confirmation(d);
  PERFORM pg_temp.ok(t.status = 'blocked' AND t.error_code = 'FRAUD_BLOCK', 'крупный платёж новому «наблюдаемому» получателю заблокирован');
  SELECT * INTO f FROM core.fraud_checks WHERE transfer_id = d;
  PERFORM pg_temp.ok(f.decision = 'block' AND jsonb_array_length(f.triggered_rules) = 3, 'сработали 3 правила, причина сохранена: ' || f.explanation);

  -- небольшой платёж тому же получателю → review: можно подтвердить, но клиенту показывается предупреждение
  d := pg_temp.mk_draft('a0000000-0000-4000-8000-000000000001','b0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000008', 500, timestamptz '2026-12-01 12:00+03');
  t := core.fn_request_confirmation(d);
  PERFORM pg_temp.ok(t.status = 'pending_confirmation' AND
                     (SELECT decision FROM core.fraud_checks WHERE transfer_id = d) = 'review', 'средний риск → review, платёж ждёт подтверждения');

  -- непройденная верификация
  d := pg_temp.mk_draft('a0000000-0000-4000-8000-000000000003','b0000000-0000-4000-8000-000000000003','c0000000-0000-4000-8000-000000000001', 50, timestamptz '2026-12-01 12:00+03');
  t := core.fn_request_confirmation(d);
  PERFORM pg_temp.ok(t.status = 'blocked' AND t.error_code = 'CLIENT_NOT_VERIFIED', 'клиент без верификации не может платить');
END $$;

\echo '--- 6. Недостаточно средств ---'
DO $$
DECLARE d uuid; t core.transfers;
BEGIN
  d := pg_temp.mk_draft('a0000000-0000-4000-8000-000000000002','b0000000-0000-4000-8000-000000000002','c0000000-0000-4000-8000-000000000001', 5000, timestamptz '2026-12-01 12:00+03');
  PERFORM core.fn_request_confirmation(d);
  PERFORM core.fn_record_confirmation(d, 'confirmed', 'chat', 'да');
  t := core.fn_execute_transfer(d);
  PERFORM pg_temp.ok(t.status = 'failed' AND t.error_code = 'INSUFFICIENT_FUNDS', 'при нехватке средств: failed + понятное сообщение: ' || t.error_message);
END $$;

\echo '--- 7. Append-only ---'
DO $$
BEGIN
  PERFORM pg_temp.fails('UPDATE core.audit_log SET severity = ''info''', 'append-only', 'audit_log нельзя изменить');
  PERFORM pg_temp.fails('DELETE FROM core.audit_log', 'append-only', 'audit_log нельзя удалить');
  PERFORM pg_temp.fails('TRUNCATE core.audit_log', 'append-only', 'audit_log нельзя очистить');
  PERFORM pg_temp.fails('UPDATE core.transfer_confirmations SET decision = ''declined''', 'append-only', 'подтверждения нельзя переписать');
  PERFORM pg_temp.fails('DELETE FROM core.fraud_checks', 'append-only', 'результаты антифрода нельзя удалить');
END $$;

\echo '--- 8. Функции для ИИ: прогноз и поиск ---'
DO $$
DECLARE f record; n int;
BEGIN
  SELECT * INTO f FROM core.fn_forecast_balance('a0000000-0000-4000-8000-000000000001', current_date + 7);
  PERFORM pg_temp.ok(f.projected_balance = f.balance_now + f.expected_in - f.expected_out, 'прогноз = баланс + поступления − списания');
  SELECT count(*) INTO n FROM core.fn_find_transactions('a0000000-0000-4000-8000-000000000001', 'Альфа', NULL, NULL, 'out');
  PERFORM pg_temp.ok(n >= 4, 'поиск по контрагенту «Альфа» возвращает операции с источником');
  PERFORM pg_temp.ok((SELECT count(*) FROM core.fn_find_transactions('a0000000-0000-4000-8000-000000000001', 'Несуществующий')) = 0,
      'пустой результат — не ошибка (агент предложит изменить параметры)');
END $$;

\echo '--- 9. Права ролей ---'
SET LOCAL ROLE app_agent;
DO $$
BEGIN
  PERFORM pg_temp.fails('SELECT passport_number FROM core.persons', 'permission denied', 'агент не видит паспортные данные');
  PERFORM pg_temp.fails('SELECT * FROM core.v_transfers_full', 'permission denied', 'агент не видит представление с паспортами');
  PERFORM pg_temp.fails('UPDATE core.transfers SET status = ''confirmed''', 'permission denied', 'агент не может менять статус перевода');
  PERFORM pg_temp.fails($q$SELECT core.fn_record_confirmation('00000000-0000-0000-0000-000000000000','confirmed')$q$,
      'permission denied', 'агент не может подтвердить платёж сам');
  PERFORM pg_temp.fails('SELECT core.fn_execute_transfer(''00000000-0000-0000-0000-000000000000'')',
      'permission denied', 'агент не может исполнить платёж');
  PERFORM pg_temp.fails('DELETE FROM core.audit_log', 'permission denied', 'агент не может удалять логи');
  PERFORM pg_temp.ok((SELECT count(*) FROM core.fn_find_transactions('a0000000-0000-4000-8000-000000000001','Альфа')) > 0,
      'агент при этом может искать операции');
END $$;
RESET ROLE;
ROLLBACK;

\echo '--- 10. Хранилище IBAN (отдельная БД) ---'
\connect bank_vault
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path = vault, pg_temp;
CREATE FUNCTION pg_temp.fails(p_sql text, p_frag text, p_label text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN EXECUTE p_sql;
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM ILIKE '%' || p_frag || '%' THEN RAISE NOTICE 'PASS  %  [%]', p_label, left(SQLERRM, 80); RETURN; END IF;
    RAISE EXCEPTION 'FAIL  % — другая ошибка: %', p_label, SQLERRM;
  END;
  RAISE EXCEPTION 'FAIL  % — ошибки не было', p_label;
END $$;

SET LOCAL ROLE app_agent;
DO $$ BEGIN
  PERFORM pg_temp.fails('SELECT iban FROM vault.ibans', 'permission denied', 'агент не читает vault напрямую');
  PERFORM pg_temp.fails($q$SELECT vault.get_iban('b0000000-0000-4000-8000-000000000001','тест')$q$, 'permission denied', 'агент не вызывает get_iban');
END $$;
RESET ROLE;
SET LOCAL ROLE vault_service;
DO $$
DECLARE v text;
BEGIN
  v := vault.get_iban('d0000000-0000-4000-8000-000000000001', 'исполнение платежа');
  IF v = 'BY00SYNT30130000000000000101' THEN RAISE NOTICE 'PASS  vault_service получает IBAN через get_iban'; ELSE RAISE EXCEPTION 'FAIL get_iban'; END IF;
  PERFORM pg_temp.fails('SELECT iban FROM vault.ibans', 'permission denied', 'даже vault_service читает только через функцию');
END $$;
RESET ROLE;
DO $$ BEGIN
  IF (SELECT count(*) FROM vault.iban_access_log) >= 1 THEN RAISE NOTICE 'PASS  каждое раскрытие IBAN записано в журнал доступа';
  ELSE RAISE EXCEPTION 'FAIL журнал доступа пуст'; END IF;
  PERFORM pg_temp.fails('DELETE FROM vault.iban_access_log', 'append-only', 'журнал доступа к IBAN нельзя стереть');
END $$;
ROLLBACK;

\echo '=== ВСЕ ПРОВЕРКИ ПРОЙДЕНЫ ==='
