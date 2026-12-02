-- Canonical synthetic dataset imported from src/data/mock.ts.
CREATE TABLE IF NOT EXISTS core.web_frontend_fixture (
 key text PRIMARY KEY, payload jsonb NOT NULL, person_id uuid REFERENCES core.persons(person_id)
);
CREATE TABLE IF NOT EXISTS core.web_frontend_visitors (
 user_id uuid PRIMARY KEY REFERENCES auth.users(id), version text NOT NULL
);
ALTER TABLE core.web_frontend_fixture ENABLE ROW LEVEL SECURITY;
ALTER TABLE core.web_frontend_visitors ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON core.web_frontend_fixture,core.web_frontend_visitors FROM PUBLIC,anon,authenticated;
INSERT INTO core.web_frontend_fixture(key,payload) VALUES('frontend-v1',$frontend${"accounts": [{"id": "a1", "name": "Расчётный счёт", "number": "BY32 AKBB 3012 0000 4567 8900 0000", "currency": "BYN", "balance": 148320.55, "favorite": true, "type": "Текущий (расчётный)"}, {"id": "a2", "name": "Валютный счёт", "number": "BY48 AKBB 3012 0000 4567 8900 0111", "currency": "USD", "balance": 12480, "type": "Текущий (расчётный)"}, {"id": "a3", "name": "Валютный счёт", "number": "BY91 AKBB 3012 0000 4567 8900 0222", "currency": "EUR", "balance": 3205.4, "type": "Текущий (расчётный)"}], "banners": [{"id": "b1", "title": "Узнать кредитные возможности", "emoji": "💰", "cls": "from-[#0e7a8c] to-[#09505a] text-white"}, {"id": "b2", "title": "Депозиты", "emoji": "🐷", "cls": "from-[#67d4de] to-[#1d9a94] text-white"}, {"id": "b3", "title": "Пакет услуг", "emoji": "🛍️", "cls": "from-[#c4b5fd] to-[#f0c0e8] text-[#181c1d]"}, {"id": "b4", "title": "Реферальная программа", "emoji": "🤝", "cls": "from-[#7ad4e2] to-[#4f46a8] text-white"}], "chatMessages": [{"id": "m1", "from": "bank", "text": "Здравствуйте! Чем могу помочь?", "time": "10:02"}, {"id": "m2", "from": "me", "text": "Добрый день! Не прошёл платёж от 25.11", "time": "10:05"}, {"id": "m3", "from": "bank", "text": "Платёж ЧУП «Логистик Плюс» отклонён: недостаточно средств. Пополните счёт и отправьте документ повторно.", "time": "10:07"}], "company": {"name": "ИП «Демо Индивидуальный»", "holder": "Цебрук Дмитрий", "unp": "193456789", "manager": "Екатерина В."}, "currencySymbol": {"BYN": "Br", "USD": "$", "EUR": "€", "RUB": "₽"}, "documents": [{"id": "d1", "type": "Платёжное поручение", "date": "01.12.2026", "counterparty": "ООО «БелСтройМонтаж»", "amount": 4250, "currency": "BYN", "status": "Исполнен"}, {"id": "d2", "type": "Зарплатная ведомость", "date": "01.12.2026", "counterparty": "18 сотрудников", "amount": 28740.3, "currency": "BYN", "status": "На подпись"}, {"id": "d3", "type": "Валютный платёж", "date": "28.11.2026", "counterparty": "Shenzhen Trade Co., Ltd", "amount": 5600, "currency": "USD", "status": "В обработке"}, {"id": "d4", "type": "Платёжное поручение", "date": "27.11.2026", "counterparty": "ИМНС по Советскому району", "amount": 1912.75, "currency": "BYN", "status": "Исполнен"}, {"id": "d5", "type": "ЕРИП", "date": "26.11.2026", "counterparty": "Белтелеком", "amount": 89.9, "currency": "BYN", "status": "Исполнен"}, {"id": "d6", "type": "Платёжное поручение", "date": "25.11.2026", "counterparty": "ЧУП «Логистик Плюс»", "amount": 740, "currency": "BYN", "status": "Отклонён"}, {"id": "d7", "type": "Заявка на депозит", "date": "24.11.2026", "counterparty": "Открытие депозита 3,5%", "amount": 50000, "currency": "BYN", "status": "Черновик"}], "eripTree": [{"id": "e1", "title": "Коммунальные услуги", "children": ["Электроэнергия", "Водоснабжение", "Техобслуживание"]}, {"id": "e2", "title": "Интернет и ТВ", "children": ["Белтелеком", "А1", "МТС"]}, {"id": "e3", "title": "Налоги и сборы", "children": ["ИМНС", "ФСЗН", "Белгосстрах"]}, {"id": "e4", "title": "Поставщики", "children": ["По номеру счёта", "По УНП"]}], "exchangeRates": [{"code": "USD", "buy": 3.2412, "sell": 3.268}, {"code": "EUR", "buy": 3.451, "sell": 3.4825}, {"code": "RUB", "buy": 3.681, "sell": 3.744}], "notifications": [{"id": "n1", "title": "Списание со счёта", "text": "−4 250,00 Br · ООО «БелСтройМонтаж»", "time": "09:41", "unread": true}, {"id": "n2", "title": "Документ на подпись", "text": "Зарплатная ведомость ожидает подписания", "time": "08:15", "unread": true}, {"id": "n3", "title": "Зачисление", "text": "+12 300,00 Br · ОАО «Монолит»", "time": "Вчера", "unread": false}], "operations": [{"id": "o1", "date": "02.12.2026", "counterparty": "ОАО «Монолит»", "purpose": "Оплата по счёту № 118", "amount": 12300, "currency": "BYN"}, {"id": "o2", "date": "02.12.2026", "counterparty": "ООО «БелСтройМонтаж»", "purpose": "Оплата поставки материалов", "amount": -4250, "currency": "BYN"}, {"id": "o3", "date": "01.12.2026", "counterparty": "ИМНС по Советскому району", "purpose": "Налог на прибыль", "amount": -1912.75, "currency": "BYN"}, {"id": "o4", "date": "01.12.2026", "counterparty": "ЧУП «Логистик Плюс»", "purpose": "Транспортные услуги", "amount": -740, "currency": "BYN"}, {"id": "o5", "date": "28.11.2026", "counterparty": "ОАО «Хороший Контрагент»", "purpose": "Оплата поставки", "amount": -1535, "currency": "BYN"}, {"id": "o6", "date": "28.11.2026", "counterparty": "Shenzhen Trade Co., Ltd", "purpose": "Валютный платёж по контракту", "amount": -5600, "currency": "USD"}, {"id": "o7", "date": "27.11.2026", "counterparty": "ИП Цебрук Д. А.", "purpose": "Личный доход ИП", "amount": 800, "currency": "BYN"}, {"id": "o8", "date": "26.11.2026", "counterparty": "Белтелеком", "purpose": "ЕРИП · связь", "amount": -89.9, "currency": "BYN"}], "paymentFx": [[{"id": "swift", "title": "За пределы РБ", "sub": "Платёж в иностранной валюте", "icon": "globe", "to": "payment"}, {"id": "rf", "title": "Платёж в РФ", "sub": "В российских рублях", "icon": "flag", "to": "payment"}], [{"id": "convert", "title": "Конвертация валют", "sub": "Обмен между своими счетами", "icon": "repeat", "to": "payment"}]], "paymentRub": [[{"id": "rb", "title": "Внутри РБ", "sub": "В белорусских рублях", "icon": "briefcase", "to": "payment"}, {"id": "own", "title": "Между своими счетами", "icon": "repeat", "to": "payment"}, {"id": "instant", "title": "Мгновенный платёж", "sub": "24/7", "icon": "zap", "to": "payment"}, {"id": "erip", "title": "ЕРИП", "sub": "Оплата госпошлины", "icon": "erip", "to": "erip"}], [{"id": "salary", "title": "Зарплата", "sub": "Выплаты физическим лицам", "icon": "monitor", "to": "payment"}, {"id": "ip", "title": "Личный доход ИП", "icon": "income", "to": "payment"}], [{"id": "card", "title": "Перевод на карту", "sub": "Для владельцев корпокарт", "icon": "card", "to": "payment"}]], "productBusiness": [{"id": "credit-limit", "title": "Кредитные возможности", "sub": "Узнайте доступный кредитный лимит", "emoji": "📈", "badge": "Новый"}, {"id": "kyc", "title": "Проверка контрагента", "sub": "Проверяйте, а не рискуйте", "emoji": "🔍", "badge": "Хит"}, {"id": "salary", "title": "Зарплатный проект", "sub": "Зачисляйте зарплату на выгодных условиях", "emoji": "🧲"}, {"id": "acquiring", "title": "Эквайринг", "sub": "Решение для приёма платежей", "emoji": "💳", "badge": "Хит"}, {"id": "inkass", "title": "Самоинкассация", "sub": "Пополняйте наличными в банкоматах без ожидания", "emoji": "🏧"}, {"id": "bittax", "title": "BitTax", "sub": "Сервис по автоматическому бухгалтерскому учёту", "emoji": "🧮", "badge": "Новый"}, {"id": "insales", "title": "Платформа inSales", "sub": "Интернет-магазин без программистов", "emoji": "🛒"}], "productFinance": [{"id": "deposits", "title": "Депозиты", "emoji": "🐷"}, {"id": "credits", "title": "Кредиты", "emoji": "💰"}, {"id": "cards", "title": "Карты", "emoji": "💳"}, {"id": "request", "title": "Заявка на продукт", "emoji": "✈️"}], "productService": [{"id": "new-acc", "title": "Новый счёт", "emoji": "🌱"}, {"id": "packages", "title": "Пакеты услуг", "emoji": "🛍️"}, {"id": "cert", "title": "Выдача справки", "emoji": "📋"}]}$frontend$::jsonb) ON CONFLICT(key) DO NOTHING;

DO $seed$
DECLARE d jsonb; p uuid; a uuid; cp uuid; ca uuid; t uuid; item jsonb; ts timestamptz; nm text;
BEGIN
 SELECT payload,person_id INTO d,p FROM core.web_frontend_fixture WHERE key='frontend-v1' FOR UPDATE;
 IF p IS NOT NULL THEN RETURN; END IF;
 INSERT INTO core.persons(full_name,birth_year,passport_number,phone,is_verified,verified_at)
 VALUES(d->'company'->>'name',1990,'FR'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10)),'+375290000000',true,now()) RETURNING person_id INTO p;
 FOR item IN SELECT value FROM jsonb_array_elements(d->'accounts') LOOP
  INSERT INTO core.accounts(account_id,person_id,currency,balance,iban_masked,is_primary,label)
  VALUES(gen_random_uuid(),p,item->>'currency',1000000,item->>'number',item->>'currency'='BYN',item->>'name');
 END LOOP;
 FOR nm IN SELECT DISTINCT value->>'counterparty' FROM jsonb_array_elements((d->'operations')||(d->'documents')) LOOP
  SELECT counterparty_id INTO cp FROM core.counterparties WHERE name=nm LIMIT 1;
  IF cp IS NULL THEN
   INSERT INTO core.counterparties(kind,name,category,notes) VALUES('legal_entity',nm,'other','Синтетический контрагент из макета FinPilot') RETURNING counterparty_id INTO cp;
  END IF;
  IF NOT EXISTS(SELECT 1 FROM core.counterparty_accounts WHERE counterparty_id=cp) THEN
   INSERT INTO core.counterparty_accounts(counterparty_account_id,counterparty_id,iban_masked,bank_name)
   VALUES(gen_random_uuid(),cp,'BY00'||repeat('•',20)||lpad((floor(random()*10000))::int::text,4,'0'),'Синтетический банк');
  END IF;
 END LOOP;
 FOR item IN SELECT value FROM jsonb_array_elements(d->'operations') LOOP
  SELECT account_id INTO a FROM core.accounts WHERE person_id=p AND currency=item->>'currency';
  SELECT counterparty_id INTO cp FROM core.counterparties WHERE name=item->>'counterparty' LIMIT 1;
  SELECT counterparty_account_id INTO ca FROM core.counterparty_accounts WHERE counterparty_id=cp AND is_default LIMIT 1;
  ts:=to_date(item->>'date','DD.MM.YYYY')::timestamp+interval '12 hours';
  IF (item->>'amount')::numeric>0 THEN
   INSERT INTO core.transfers(person_id,own_account_id,direction,counterparty_id,counterparty_account_id,amount,currency,purpose,status,created_at,executed_at,idempotency_key)
   VALUES(p,a,'in',cp,ca,(item->>'amount')::numeric,item->>'currency',item->>'purpose','executed',ts,ts,'frontend-v1:'||(item->>'id'));
  ELSE
   INSERT INTO core.transfers(person_id,own_account_id,direction,counterparty_id,counterparty_account_id,amount,currency,purpose,created_at,idempotency_key)
   VALUES(p,a,'out',cp,ca,abs((item->>'amount')::numeric),item->>'currency',item->>'purpose',ts,'frontend-v1:'||(item->>'id')) RETURNING transfer_id INTO t;
   PERFORM core.fn_request_confirmation(t,interval '5 minutes',NULL,ts);
   PERFORM core.fn_record_confirmation(t,'confirmed','chat','Импорт синтетической истории макета',true,NULL,ts+interval '1 minute');
   PERFORM core.fn_execute_transfer(t,NULL,ts+interval '2 minutes');
  END IF;
 END LOOP;
 FOR item IN SELECT value FROM jsonb_array_elements(d->'accounts') LOOP
  UPDATE core.accounts SET balance=(item->>'balance')::numeric WHERE person_id=p AND currency=item->>'currency';
 END LOOP;
 UPDATE core.web_frontend_fixture SET person_id=p WHERE key='frontend-v1';
END $seed$;

CREATE OR REPLACE FUNCTION core.web_sync_frontend(p_user uuid) RETURNS void
LANGUAGE plpgsql SET search_path=core,pg_temp AS $$
DECLARE w core.web_users; d jsonb; item jsonb; a uuid; baseline numeric;
BEGIN
 IF EXISTS(SELECT 1 FROM core.web_frontend_visitors WHERE user_id=p_user AND version='frontend-v1') THEN RETURN; END IF;
 SELECT * INTO STRICT w FROM core.web_users WHERE user_id=p_user;
 SELECT payload INTO STRICT d FROM core.web_frontend_fixture WHERE key='frontend-v1';
 SELECT balance INTO STRICT baseline FROM core.accounts WHERE person_id='a0000000-0000-4000-8000-000000000001' AND is_primary;
 FOR item IN SELECT value FROM jsonb_array_elements(d->'accounts') LOOP
  SELECT account_id INTO a FROM core.accounts WHERE person_id=w.person_id AND currency=item->>'currency' ORDER BY is_primary DESC LIMIT 1 FOR UPDATE;
  IF a IS NULL THEN
   INSERT INTO core.accounts(account_id,person_id,currency,balance,iban_masked,is_primary,label)
   VALUES(gen_random_uuid(),w.person_id,item->>'currency',(item->>'balance')::numeric,item->>'number',item->>'currency'='BYN',item->>'name');
  ELSE
   -- Keep each visitor's accumulated debit/credit relative to the old demo baseline.
   UPDATE core.accounts SET balance=balance+(item->>'balance')::numeric-CASE WHEN currency='BYN' THEN baseline ELSE (item->>'balance')::numeric END,
    iban_masked=item->>'number',label=item->>'name' WHERE account_id=a;
  END IF;
 END LOOP;
 INSERT INTO core.web_frontend_visitors(user_id,version) VALUES(p_user,'frontend-v1');
END $$;
REVOKE ALL ON FUNCTION core.web_sync_frontend(uuid) FROM PUBLIC,anon,authenticated;
