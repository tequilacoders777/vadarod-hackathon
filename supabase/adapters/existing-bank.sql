BEGIN;
-- Apply only to the provided preloaded bank project, not to an empty database.
DO $$ BEGIN
 IF to_regclass('core.web_users') IS NOT NULL OR to_regprocedure('public.finpilot_api(uuid,text,jsonb)') IS NOT NULL THEN
  RAISE EXCEPTION 'FinPilot adapter already exists; inspect its version before replacing it';
 END IF;
 IF NOT EXISTS(SELECT FROM core.persons WHERE person_id='a0000000-0000-4000-8000-000000000001' AND is_synthetic) THEN
  RAISE EXCEPTION 'Expected synthetic fixture profile is missing';
 END IF;
 IF EXISTS(SELECT FROM core.persons WHERE NOT is_synthetic) THEN
  RAISE EXCEPTION 'This adapter is for a synthetic bank only';
 END IF;
END $$;
ALTER TABLE core.agent_runs DROP CONSTRAINT agent_runs_llm_location_check;
ALTER TABLE core.agent_runs ADD CONSTRAINT agent_runs_llm_location_check
 CHECK (llm_location IN ('local','private_contour','external_api'));

CREATE TABLE core.web_users (
 user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
 person_id uuid UNIQUE NOT NULL REFERENCES core.persons(person_id),
 session_id uuid UNIQUE NOT NULL REFERENCES core.chat_sessions(session_id),
 pending uuid REFERENCES core.transfers(transfer_id), last_result jsonb NOT NULL DEFAULT '{}',
 day date NOT NULL DEFAULT current_date, requests int NOT NULL DEFAULT 0
);
ALTER TABLE core.web_users ENABLE ROW LEVEL SECURITY;

CREATE FUNCTION core.web_bootstrap(p_user uuid) RETURNS core.web_users
LANGUAGE plpgsql SECURITY DEFINER SET search_path=core,pg_temp AS $$
DECLARE w core.web_users; p uuid; a uuid; s uuid;
BEGIN
 PERFORM pg_advisory_xact_lock(hashtextextended(p_user::text,0));
 SELECT * INTO w FROM core.web_users WHERE user_id=p_user;
 IF FOUND THEN RETURN w; END IF;
 IF NOT EXISTS(SELECT FROM auth.users WHERE id=p_user) THEN RAISE EXCEPTION 'Unauthorized'; END IF;
 p:=gen_random_uuid(); a:=gen_random_uuid(); s:=gen_random_uuid();
 INSERT INTO core.persons(person_id,full_name,birth_year,passport_number,phone,is_active,is_verified,verified_at)
 VALUES(p,'Демо-предприниматель',1990,upper(substr(replace(p::text,'-',''),1,12)),'+375290000000',true,true,now());
 INSERT INTO core.accounts(account_id,person_id,balance,iban_masked,is_primary)
 SELECT a,p,balance,iban_masked,true FROM core.accounts WHERE person_id='a0000000-0000-4000-8000-000000000001' AND is_primary AND currency='BYN';
 IF NOT FOUND THEN RAISE EXCEPTION 'Synthetic source account is missing'; END IF;
 INSERT INTO core.chat_sessions(session_id,person_id) VALUES(s,p);
 INSERT INTO core.web_users(user_id,person_id,session_id) VALUES(p_user,p,s) RETURNING * INTO w;
 RETURN w;
END $$;

CREATE FUNCTION core.web_snapshot(p uuid) RETURNS jsonb
LANGUAGE sql STABLE SET search_path=core,pg_temp AS $$
 SELECT jsonb_build_object(
 'simulation',true,
 'profile',(SELECT jsonb_build_object('name',full_name,'unp',unp,'phone',phone) FROM core.persons WHERE person_id=p),
 'accounts',(SELECT coalesce(jsonb_agg(jsonb_build_object('id',account_id,'name','Расчётный счёт','number',iban_masked,'currency',currency,'balance',balance,'type','Текущий (расчётный)','favorite',true)),'[]') FROM core.accounts WHERE person_id=p),
 'operations',(SELECT coalesce(jsonb_agg(q ORDER BY q.date DESC),'[]') FROM (
 SELECT t.transfer_id AS id,to_char(coalesce(t.executed_at,t.created_at),'YYYY-MM-DD') AS date,c.name AS counterparty,t.purpose,
 CASE WHEN t.direction='out' THEN -t.amount ELSE t.amount END AS amount,t.currency
 FROM core.transfers t JOIN core.counterparties c USING(counterparty_id)
 WHERE t.person_id IN(p,'a0000000-0000-4000-8000-000000000001') AND t.status='executed' ORDER BY coalesce(t.executed_at,t.created_at) DESC LIMIT 50)q),
 'documents',(SELECT coalesce(jsonb_agg(q),'[]') FROM (
 SELECT transfer_id AS id,'Платёжное поручение' AS type,to_char(t.created_at,'YYYY-MM-DD') AS date,c.name AS counterparty,amount,currency,
 CASE status WHEN 'executed' THEN 'Исполнен' WHEN 'pending_confirmation' THEN 'На подпись' WHEN 'confirmed' THEN 'В обработке' WHEN 'draft' THEN 'Черновик' ELSE 'Отклонён' END AS status
 FROM core.transfers t JOIN core.counterparties c USING(counterparty_id) WHERE t.person_id=p ORDER BY t.created_at DESC LIMIT 50)q));
$$;

CREATE FUNCTION core.fmt_money(n numeric) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path=core,pg_temp AS $$ SELECT replace(to_char(n,'FM999999990D00'),'.',',') $$;

CREATE FUNCTION core.fmt_money(n numeric) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path=core,pg_temp AS $$ SELECT replace(to_char(n,'FM999999990D00'),'.',',') $$;

CREATE FUNCTION public.finpilot_api(p_user uuid,p_action text,p_data jsonb DEFAULT '{}') RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path=core,pg_temp AS $$
DECLARE w core.web_users; p uuid; aid uuid; sid uuid; cp core.counterparties; ca core.counterparty_accounts;
 t core.transfers; src core.transfers; conf core.transfer_confirmations; rid uuid; v_intent text; v_peer text;
 v_amount numeric; v_purpose text; v_reply text; res jsonb:='{}'; items jsonb; forecast jsonb;
 v_balance numeric; outgoing numeric; incoming numeric; lastday date; matches int;
 v_missing text[]; v_ftext text;
BEGIN
 w:=core.web_bootstrap(p_user); p:=w.person_id; sid:=w.session_id;
 -- Serialize every mutation of a visitor's context, draft and balance.
 SELECT * INTO w FROM core.web_users WHERE user_id=p_user FOR UPDATE;
 SELECT account_id,balance INTO aid,v_balance FROM core.accounts WHERE person_id=p AND is_primary;
 IF p_action='dashboard' THEN
 SELECT * INTO t FROM core.transfers WHERE transfer_id=w.pending AND status='pending_confirmation';
 IF FOUND THEN
 SELECT * INTO cp FROM core.counterparties WHERE counterparty_id=t.counterparty_id;
 SELECT * INTO ca FROM core.counterparty_accounts WHERE counterparty_account_id=t.counterparty_account_id;
 res:=jsonb_build_object('id',t.transfer_id,'recipient',cp.name,'account',ca.iban_masked,'bank',ca.bank_name,'amount',t.amount,'currency',t.currency,'purpose',t.purpose,'expires_at',t.confirmation_expires_at);
 ELSE res:='null'::jsonb; END IF;
 RETURN core.web_snapshot(p)||jsonb_build_object('pending',res);
 END IF;
 IF p_action='context' THEN
   IF w.day<>current_date THEN UPDATE core.web_users SET requests=0,day=current_date WHERE user_id=p_user; w.requests:=0; END IF;
   IF w.requests>=100 THEN RAISE EXCEPTION 'DAILY_LIMIT'; END IF;
   UPDATE core.web_users SET requests=requests+1 WHERE user_id=p_user;
   RETURN jsonb_build_object('context',(SELECT state FROM core.chat_sessions WHERE session_id=sid),
    'counterparties',(SELECT jsonb_agg(jsonb_build_object('name',name,'category',category)) FROM core.counterparties));
 END IF;
 IF p_action='audit' THEN
   RETURN jsonb_build_object('events',(SELECT coalesce(jsonb_agg(q),'[]') FROM (
    SELECT event_type AS event,event_time AS ts,payload AS data FROM core.audit_log WHERE person_id=p ORDER BY event_time DESC LIMIT 100)q));
 END IF;
 IF p_action='decision' THEN
   SELECT * INTO t FROM core.transfers WHERE transfer_id=(p_data->>'draft_id')::uuid AND person_id=p FOR UPDATE;
   IF NOT FOUND THEN RAISE EXCEPTION 'DRAFT_NOT_FOUND'; END IF;
   IF t.status IN('executed','declined','expired','blocked','failed') THEN
    RETURN jsonb_build_object('status',t.status,'reply','Решение уже обработано. Повторного списания нет.','snapshot',core.web_snapshot(p));
   END IF;
   IF t.transfer_id IS DISTINCT FROM w.pending THEN RAISE EXCEPTION 'DRAFT_SUPERSEDED'; END IF;
   IF t.confirmation_expires_at<clock_timestamp() THEN
    conf:=core.fn_record_confirmation(t.transfer_id,'timeout','chat','Истёк срок');
    v_reply:='Срок черновика истёк (10 минут). Платёж не отправлен — подготовьте новый.';
   ELSIF p_data->>'action'='approve' THEN
    conf:=core.fn_record_confirmation(t.transfer_id,'confirmed','chat','Нажата кнопка подтверждения');
    t:=core.fn_execute_transfer(t.transfer_id);
    v_reply:=CASE WHEN t.status='executed' THEN 'Платёж принят учебной системой: '||core.fmt_money(t.amount)||' '||t.currency||' получателю '||(SELECT name FROM core.counterparties WHERE counterparty_id=t.counterparty_id)||'. Баланс обновлён. Реального перевода нет.' ELSE coalesce(t.error_message,'Платёж не выполнен.') END;
   ELSIF p_data->>'action'='cancel' THEN
    conf:=core.fn_record_confirmation(t.transfer_id,'declined','chat','Нажата кнопка отмены'); v_reply:='Черновик отменён. Списания нет.';
   ELSE RAISE EXCEPTION 'INVALID_DECISION'; END IF;
   UPDATE core.web_users SET pending=NULL WHERE user_id=p_user;
   SELECT * INTO t FROM core.transfers WHERE transfer_id=(p_data->>'draft_id')::uuid;
   res:=jsonb_build_object('status',t.status,'reply',v_reply,'snapshot',core.web_snapshot(p));
   UPDATE core.web_users SET last_result=res WHERE user_id=p_user;
   RETURN res;
 END IF;
 IF p_action<>'apply_plan' THEN RAISE EXCEPTION 'INVALID_ACTION'; END IF;
 IF length(coalesce(p_data->>'message','')) NOT BETWEEN 1 AND 1000 THEN RAISE EXCEPTION 'INVALID_MESSAGE'; END IF;
 v_intent:=p_data->'plan'->>'intent'; v_peer:=nullif(trim(p_data->'plan'->>'peer'),'');
 IF v_intent NOT IN('search','repeat','repeat_forecast','payment','forecast','balance','explain','cancel','clarify','out_of_scope','confirm') THEN RAISE EXCEPTION 'INVALID_PLAN'; END IF;
 INSERT INTO core.agent_runs(session_id,person_id,user_query,intent,llm_model,llm_location)
 VALUES(sid,p,p_data->>'message',CASE v_intent WHEN 'search' THEN 'transaction_search' WHEN 'repeat' THEN 'payment_repeat' WHEN 'repeat_forecast' THEN 'payment_repeat' WHEN 'payment' THEN 'payment_new' WHEN 'forecast' THEN 'forecast' ELSE 'other' END,p_data->>'model','external_api') RETURNING run_id INTO rid;
 INSERT INTO core.chat_messages(session_id,run_id,role,content) VALUES(sid,rid,'user',p_data->>'message');
 IF v_intent='explain' THEN
   res:=jsonb_build_object('status','explained','reply',CASE WHEN w.last_result='{}'::jsonb THEN 'Действий ещё не было — пока нечего объяснять.' ELSE 'Как я пришёл к ответу. Факты из базы: '||coalesce(w.last_result->>'reply','—')||' Выполненные шаги: принял запрос, нашёл данные в банковской базе и рассчитал результат; платежи подтверждает только человек кнопкой на карточке. Допущения: '||coalesce((SELECT string_agg(x,' ') FROM jsonb_array_elements_text(w.last_result->'forecast'->'assumptions') AS t(x)),'не применялись — расчёт основан только на точных фактах.') END,'explanation',w.last_result->'explanation');
 ELSIF v_intent='cancel' THEN
   IF w.pending IS NOT NULL THEN PERFORM public.finpilot_api(p_user,'decision',jsonb_build_object('draft_id',w.pending,'action','cancel')); END IF;
   res:=jsonb_build_object('status','cancelled','reply','Подготовленный черновик отменён. Списания нет.');
 ELSIF v_intent='confirm' THEN
   res:=jsonb_build_object('status','clarify','reply','Подтвердите точные реквизиты кнопкой на карточке платежа. Текст в чате не отправляет платёж.');
 ELSIF v_intent IN('out_of_scope','clarify') THEN
   res:=jsonb_build_object('status','clarify','reply','Не совсем понял запрос. Могу найти операцию по получателю, повторить или подготовить платёж, показать баланс и прогноз до конца месяца. Например: «Найди последний платёж ООО «Альфа»».');
 ELSE
   IF v_intent IN('search','repeat','repeat_forecast','payment') THEN
    SELECT count(*) INTO matches FROM core.counterparties WHERE v_peer IS NOT NULL AND (name ILIKE '%'||replace(replace(v_peer,'%',''), '_','')||'%' OR (v_peer='аренда' AND category='landlord') OR (v_peer='поставщик' AND category='supplier'));
    IF matches<>1 THEN
      res:=jsonb_build_object('status','clarify','reply','Не удалось определить получателя. Уточните название контрагента (например, ООО «Альфа» или ОДО «Гамма Офис») или категорию: «аренда» или «поставщик».');
    ELSE
      SELECT * INTO cp FROM core.counterparties WHERE name ILIKE '%'||replace(replace(v_peer,'%',''), '_','')||'%' OR (v_peer='аренда' AND category='landlord') OR (v_peer='поставщик' AND category='supplier') LIMIT 1;
      SELECT coalesce(jsonb_agg(q ORDER BY q.op_time DESC),'[]') INTO items FROM (
       SELECT * FROM core.fn_find_transactions(p,cp.name,NULL,NULL,'out',true,10)
       UNION ALL SELECT * FROM core.fn_find_transactions('a0000000-0000-4000-8000-000000000001',cp.name,NULL,NULL,'out',true,10))q;
      IF v_intent='search' THEN
       res:=jsonb_build_object('status','found','reply',CASE WHEN jsonb_array_length(items)=0 THEN 'Операций получателю '||cp.name||' не найдено. Уточните название контрагента, измените период поиска или введите реквизиты вручную.' ELSE 'Последний платёж получателю '||cp.name||': '||core.fmt_money((items->0->>'amount')::numeric)||' BYN от '||to_char((items->0->>'op_time')::timestamptz,'DD.MM.YYYY')||', назначение: «'||(items->0->>'purpose')||'». Источник: выписка по счёту «Расчётный счёт BYN».' END,'transactions',items);
      ELSIF v_intent IN('repeat','repeat_forecast') AND jsonb_array_length(items)=0 THEN
       res:=jsonb_build_object('status','clarify','reply','Нет исходной операции для повтора получателю '||cp.name||'. Уточните период или другого получателя.');
      ELSE
       SELECT * INTO ca FROM core.counterparty_accounts WHERE counterparty_id=cp.counterparty_id AND is_default LIMIT 1;
       IF v_intent IN('repeat','repeat_forecast') THEN
         SELECT * INTO src FROM core.transfers WHERE transfer_id=(items->0->>'transfer_id')::uuid;
         v_amount:=src.amount; v_purpose:=src.purpose;
       ELSE
         v_missing:='{}';
         IF coalesce(p_data->'plan'->>'amount','') !~ '^[0-9]{1,7}([.,][0-9]{1,2})?$' THEN
          v_missing:=array_append(v_missing,'сумму платежа (например, 150 BYN)');
         ELSE v_amount:=replace(p_data->'plan'->>'amount',',','.')::numeric; END IF;
         v_purpose:=nullif(trim(p_data->'plan'->>'purpose'),'');
         IF v_purpose IS NULL THEN v_missing:=array_append(v_missing,'назначение платежа'); END IF;
         IF array_length(v_missing,1) IS NOT NULL THEN
          res:=jsonb_build_object('status','clarify','reply','Для платежа получателю '||cp.name||' уточните, пожалуйста: '||(SELECT string_agg(n||') '||m,'; ' ORDER BY n) FROM unnest(v_missing) WITH ORDINALITY AS t(m,n))||'.');
         END IF;
       END IF;
       IF res='{}' THEN
        IF v_amount<=0 OR v_amount>v_balance THEN res:=jsonb_build_object('status','error','reply','Недостаточно средств: доступно '||core.fmt_money(v_balance)||' BYN, требуется '||core.fmt_money(v_amount)||' BYN. Платёж не подготовлен.');
        ELSE
         IF w.pending IS NOT NULL THEN PERFORM public.finpilot_api(p_user,'decision',jsonb_build_object('draft_id',w.pending,'action','cancel')); END IF;
         INSERT INTO core.transfers(person_id,own_account_id,direction,counterparty_id,counterparty_account_id,amount,purpose,category,based_on_transfer_id,run_id)
         VALUES(p,aid,'out',cp.counterparty_id,ca.counterparty_account_id,v_amount,v_purpose,CASE WHEN cp.category='landlord' THEN 'rent' ELSE 'supplier' END,src.transfer_id,rid) RETURNING * INTO t;
         t:=core.fn_request_confirmation(t.transfer_id,interval '10 minutes',rid);
         IF t.status='blocked' THEN res:=jsonb_build_object('status','blocked','reply',t.error_message);
         ELSE
          UPDATE core.web_users SET pending=t.transfer_id WHERE user_id=p_user;
          res:=jsonb_build_object('status','draft','reply','Черновик платежа подготовлен: '||core.fmt_money(t.amount)||' '||t.currency||' получателю '||cp.name||' со счёта «Расчётный счёт BYN». Проверьте реквизиты на карточке и подтвердите кнопкой — без подтверждения деньги не уйдут.',
           'draft',jsonb_build_object('id',t.transfer_id,'recipient',cp.name,'account',ca.iban_masked,'bank',ca.bank_name,'amount',t.amount,'currency',t.currency,'purpose',t.purpose,'expires_at',t.confirmation_expires_at));
         END IF;
        END IF;
       END IF;
      END IF;
    END IF;
   ELSIF v_intent='balance' THEN res:=jsonb_build_object('status','ok','reply','Доступный баланс: '||core.fmt_money(v_balance)||' BYN на счёте «Расчётный счёт BYN».');
   END IF;
   IF v_intent IN('forecast','repeat_forecast') AND (v_intent='forecast' OR res->>'status'='draft') THEN
    lastday:=(date_trunc('month',current_date)+interval '1 month - 1 day')::date;
    SELECT coalesce(sum(amount) FILTER(WHERE direction='out'),0),coalesce(sum(amount) FILTER(WHERE direction='in'),0) INTO outgoing,incoming
    FROM core.fn_upcoming_cashflow('a0000000-0000-4000-8000-000000000001',lastday);
    forecast:=jsonb_build_object('balance',v_balance,'planned_out',outgoing,'expected_in',incoming,'new_payment',coalesce(v_amount,0),'end',v_balance-outgoing-coalesce(v_amount,0),'until',lastday,
     'assumptions',jsonb_build_array('В базе нет данных о будущих поступлениях — они не учтены.','В базе нет данных о ежедневных тратах — неизвестные расходы могут уменьшить остаток.'));
    v_ftext:='Прогноз до '||to_char(lastday,'DD.MM.YYYY')||': баланс '||core.fmt_money(v_balance)||' BYN − известные списания '||core.fmt_money(outgoing)||' BYN'||CASE WHEN v_amount IS NULL THEN '' ELSE ' − новый платёж '||core.fmt_money(v_amount)||' BYN' END||' = остаток '||core.fmt_money(v_balance-outgoing-coalesce(v_amount,0))||' BYN. '||CASE WHEN v_balance-outgoing-coalesce(v_amount,0)>=0 THEN 'На известные списания средств хватит.' ELSE 'Средств не хватит.' END||' Пробелы в данных: нет сведений о будущих поступлениях и ежедневных тратах.';
    res:=res||jsonb_build_object('forecast',forecast,'reply',CASE WHEN res->>'reply' IS NULL THEN v_ftext ELSE res->>'reply'||' '||v_ftext END);
   END IF;
 END IF;
 res:=res||jsonb_build_object('run_id',rid,'snapshot',core.web_snapshot(p),'explanation',jsonb_build_object('model',p_data->>'model','intent',v_intent,'sources',jsonb_build_array('core.accounts','core.transfers','core.counterparties','core.scheduled_payments'),'calculation','Баланс − известные списания − новый платёж. Решение выполняет backend, модель не подтверждает платежи.'));
 UPDATE core.chat_sessions SET state=CASE WHEN res->>'status'='clarify' THEN p_data->'plan' ELSE '{}'::jsonb END,last_active_at=now() WHERE session_id=sid;
 UPDATE core.agent_runs SET status=CASE WHEN res->>'status'='draft' THEN 'awaiting_confirmation' WHEN res->>'status'='clarify' THEN 'awaiting_clarification' ELSE 'completed' END,
 final_answer=res->>'reply',result=res,finished_at=now() WHERE run_id=rid;
 INSERT INTO core.chat_messages(session_id,run_id,role,content) VALUES(sid,rid,'assistant',res->>'reply');
 UPDATE core.web_users SET last_result=res WHERE user_id=p_user;
 RETURN res;
END $$;

REVOKE ALL ON FUNCTION core.web_bootstrap(uuid),core.web_snapshot(uuid) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON TABLE core.web_users FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.finpilot_api(uuid,text,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.finpilot_api(uuid,text,jsonb) TO service_role;
COMMIT;
