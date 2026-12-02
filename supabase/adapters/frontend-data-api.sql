CREATE OR REPLACE FUNCTION core.web_bootstrap(p_user uuid)
 RETURNS core.web_users
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'core', 'pg_temp'
AS $function$
declare
  w core.web_users;
  p uuid;
  a uuid;
  s uuid;
  tmpl core.accounts;
begin
  perform pg_advisory_xact_lock(hashtextextended(p_user::text, 0));
  select * into w from core.web_users where user_id = p_user;
  if found then
    perform core.web_sync_frontend(p_user);
    return w;
  end if;
  if not exists (select from auth.users where id = p_user) then
    raise exception 'Unauthorized';
  end if;

  select * into tmpl
    from core.accounts
   where is_primary
     and status = 'open'
     and currency = 'BYN'
   order by opened_at
   limit 1;
  if not found then
    raise exception 'Synthetic source account is missing';
  end if;

  p := gen_random_uuid();
  a := gen_random_uuid();
  s := gen_random_uuid();

  insert into core.persons(person_id, full_name, birth_year, passport_number, phone, is_active, is_verified, verified_at)
  values (p, 'Демо-предприниматель', 1990, upper(substr(replace(p::text, '-', ''), 1, 12)), '+375290000000', true, true, now());

  insert into core.accounts(account_id, person_id, balance, iban_masked, is_primary, label, account_type)
  values (
    a,
    p,
    tmpl.balance,
    'BY' || lpad((floor(random() * 100))::int::text, 2, '0')
         || '••••••••••••••••••••'
         || lpad((floor(random() * 10000))::int::text, 4, '0'),
    true,
    'Расчётный счёт ' || tmpl.currency,
    'checking'
  );

  insert into core.chat_sessions(session_id, person_id) values (s, p);
  insert into core.web_users(user_id, person_id, session_id)
  values (p_user, p, s)
  returning * into w;

  perform core.web_sync_frontend(p_user);
    return w;
end
$function$
;
CREATE OR REPLACE FUNCTION core.web_snapshot(p uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO 'core', 'pg_temp'
AS $function$
  select jsonb_build_object(
    'simulation', true,
    'profile', (select jsonb_build_object('name',(SELECT payload FROM core.web_frontend_fixture WHERE key='frontend-v1')->'company'->>'name','unp',(SELECT payload FROM core.web_frontend_fixture WHERE key='frontend-v1')->'company'->>'unp','holder',(SELECT payload FROM core.web_frontend_fixture WHERE key='frontend-v1')->'company'->>'holder','manager',(SELECT payload FROM core.web_frontend_fixture WHERE key='frontend-v1')->'company'->>'manager','phone',phone) from core.persons where person_id=p),
    'catalog', (SELECT payload FROM core.web_frontend_fixture WHERE key='frontend-v1'),
    'accounts', (
      select coalesce(jsonb_agg(
               jsonb_build_object(
                 'id', account_id,
                 'name', label,
                 'number', iban_masked,
                 'currency', currency,
                 'balance', balance,
                 'type', case account_type
                           when 'checking' then 'Текущий (расчётный)'
                           when 'card' then 'Карта'
                           when 'savings' then 'Сберегательный'
                           else account_type
                         end,
                 'status', status,
                 'favorite', is_primary
               ) order by is_primary desc, opened_at
             ), '[]')
      from core.accounts
      where person_id = p
    ),
    'operations', (
      select coalesce(jsonb_agg(q order by q.date desc), '[]')
      from (
        select t.transfer_id as id,
               to_char(coalesce(t.executed_at, t.created_at), 'YYYY-MM-DD') as date,
               c.name as counterparty,
               t.purpose,
               case when t.direction = 'out' then -t.amount else t.amount end as amount,
               t.currency
        from core.transfers t
        join core.counterparties c using (counterparty_id)
        where t.person_id IN (p, 'a0000000-0000-4000-8000-000000000001'::uuid, (SELECT person_id FROM core.web_frontend_fixture WHERE key='frontend-v1'))
          and t.status = 'executed'
        order by coalesce(t.executed_at, t.created_at) desc
        limit 50
      ) q
    ),
    'documents', (
      select coalesce(jsonb_agg(q), '[]')
      from (
        select t.transfer_id as id,
               'Платёжное поручение' as type,
               to_char(t.created_at, 'YYYY-MM-DD') as date,
               c.name as counterparty,
               t.amount,
               t.currency,
               case t.status
                 when 'executed' then 'Исполнен'
                 when 'pending_confirmation' then 'На подпись'
                 when 'confirmed' then 'В обработке'
                 when 'draft' then 'Черновик'
                 when 'expired' then 'Истёк'
                 when 'declined' then 'Отклонён'
                 when 'blocked' then 'Заблокирован'
                 when 'failed' then 'Ошибка'
                 else t.status
               end as status
        from core.transfers t
        join core.counterparties c using (counterparty_id)
        where t.person_id = p
        order by t.created_at desc
        limit 50
      ) q
    ) || (SELECT coalesce(jsonb_agg(x || jsonb_build_object('id','frontend:'||(x->>'id'),'date',to_char(to_date(x->>'date','DD.MM.YYYY'),'YYYY-MM-DD'))),'[]') FROM jsonb_array_elements((SELECT payload FROM core.web_frontend_fixture WHERE key='frontend-v1')->'documents') x)
  )
$function$
;
CREATE OR REPLACE FUNCTION public.finpilot_api(p_user uuid, p_action text, p_data jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'core', 'pg_temp'
AS $function$
declare
  w core.web_users;
  p uuid;
  sid uuid;
  own core.accounts;
  cp core.counterparties;
  ca core.counterparty_accounts;
  t core.transfers;
  src core.transfers;
  lr core.agent_runs;
  rid uuid;
  drid uuid;
  aid uuid;
  v_intent text;
  v_peer text;
  v_amount numeric;
  v_purpose text;
  v_reply text;
  res jsonb := '{}';
  items jsonb;
  forecast jsonb;
  v_balance numeric;
  outgoing numeric;
  incoming numeric;
  lastday date;
  matches int;
  v_trace jsonb := '[]'::jsonb;
  v_assumptions jsonb := '[]'::jsonb;
  v_gaps jsonb := '[]'::jsonb;
  v_sources jsonb := '[]'::jsonb;
  v_missing jsonb := '[]'::jsonb;
  v_names text;
  v_draft jsonb;
  v_decision jsonb;
  v_explanation jsonb;
  v_step_base int := 0;
  v_schedule_person uuid;
begin
  w := core.web_bootstrap(p_user);
  p := w.person_id;
  sid := w.session_id;
  v_schedule_person := CASE WHEN EXISTS (SELECT 1 FROM core.scheduled_payments WHERE person_id=p AND is_active) THEN p ELSE 'a0000000-0000-4000-8000-000000000001'::uuid END;

  select * into w from core.web_users where user_id = p_user for update;

  select * into own
    from core.accounts
   where person_id = p
     and is_primary
     and status = 'open';
  if not found then
    select * into own
      from core.accounts
     where person_id = p
       and status = 'open'
     order by opened_at
     limit 1;
  end if;
  if not found then
    raise exception 'ACCOUNT_NOT_FOUND';
  end if;
  aid := own.account_id;
  v_balance := own.balance;

  if p_action in ('dashboard', 'decision', 'apply_plan') then
    perform core.fn_expire_pending(clock_timestamp());
  end if;

  if p_action = 'dashboard' then
    select * into t
      from core.transfers
     where transfer_id = w.pending
       and status = 'pending_confirmation';
    if found then
      select * into cp from core.counterparties where counterparty_id = t.counterparty_id;
      select * into ca from core.counterparty_accounts where counterparty_account_id = t.counterparty_account_id;
      select * into own from core.accounts where account_id = t.own_account_id;
      res := jsonb_build_object(
        'id', t.transfer_id,
        'recipient', cp.name,
        'account', ca.iban_masked,
        'bank', ca.bank_name,
        'source_account', own.label,
        'source_iban', own.iban_masked,
        'amount', t.amount,
        'currency', t.currency,
        'purpose', t.purpose,
        'expires_at', t.confirmation_expires_at
      );
    else
      if w.pending is not null then
        update core.web_users set pending = null where user_id = p_user;
      end if;
      res := 'null'::jsonb;
    end if;
    return core.web_snapshot(p) || jsonb_build_object('pending', res);
  end if;

  if p_action = 'context' then
    if w.day <> current_date then
      update core.web_users set requests = 0, day = current_date where user_id = p_user;
      w.requests := 0;
    end if;
    if w.requests >= 100 then
      raise exception 'DAILY_LIMIT';
    end if;
    update core.web_users set requests = requests + 1 where user_id = p_user;
    return jsonb_build_object(
      'context', (select state from core.chat_sessions where session_id = sid),
      'counterparties', (
        select jsonb_agg(jsonb_build_object('name', name, 'category', category) order by name)
        from core.counterparties
      )
    );
  end if;

  if p_action = 'audit' then
    return jsonb_build_object(
      'events', (
        select coalesce(jsonb_agg(q), '[]')
        from (
          select event_type as event, event_time as ts, payload as data
          from core.audit_log
          where person_id = p
          order by event_time desc
          limit 100
        ) q
      )
    );
  end if;

  if p_action = 'decision' then
    select * into t
      from core.transfers
     where transfer_id = (p_data->>'draft_id')::uuid
       and person_id = p
     for update;
    if not found then
      raise exception 'DRAFT_NOT_FOUND';
    end if;
    drid := t.run_id;

    if t.status in ('executed', 'declined', 'expired', 'blocked', 'failed') then
      res := jsonb_build_object(
        'status', t.status,
        'reply', 'Решение уже обработано. Повторного списания нет.',
        'snapshot', core.web_snapshot(p)
      );
      if w.pending is not null and w.pending = t.transfer_id then
        update core.web_users set pending = null where user_id = p_user;
      end if;
      if drid is not null then
        update core.agent_runs
           set status = case
                 when t.status = 'executed' then 'completed'
                 when t.status in ('declined', 'expired') then 'cancelled'
                 else 'failed'
               end,
               final_answer = coalesce(final_answer, res->>'reply'),
               result = coalesce(result, '{}'::jsonb) || res,
               finished_at = coalesce(finished_at, clock_timestamp())
         where run_id = drid
           and status in ('running', 'awaiting_confirmation', 'awaiting_clarification');
      end if;
      return res;
    end if;

    if t.transfer_id is distinct from w.pending then
      raise exception 'DRAFT_SUPERSEDED';
    end if;

    if drid is not null then
      select coalesce(jsonb_array_length(execution_trace), 0)
        into v_step_base
        from core.agent_runs
       where run_id = drid;
    end if;

    if t.confirmation_expires_at < clock_timestamp() then
      if not exists (select 1 from core.transfer_confirmations where transfer_id = t.transfer_id) then
        perform core.fn_record_confirmation(t.transfer_id, 'timeout', 'chat', 'Истёк срок');
      else
        update core.transfers
           set status = 'expired',
               error_code = 'CONFIRMATION_TIMEOUT',
               error_message = 'Подтверждение не получено в срок — платёж не отправлен'
         where transfer_id = t.transfer_id
           and status = 'pending_confirmation';
      end if;
      select * into t from core.transfers where transfer_id = t.transfer_id;
      v_reply := 'Срок черновика истёк. Платёж не отправлен.';
      v_trace := v_trace || jsonb_build_array(jsonb_build_object(
        'step', v_step_base + jsonb_array_length(v_trace) + 1,
        'type', 'confirmation',
        'description', 'Черновик истёк до решения клиента',
        'facts', jsonb_build_object('draft_id', t.transfer_id, 'decision', 'timeout'),
        'at', clock_timestamp()
      ));
    elsif p_data->>'action' = 'approve' then
      if not exists (select 1 from core.transfer_confirmations where transfer_id = t.transfer_id) then
        perform core.fn_record_confirmation(t.transfer_id, 'confirmed', 'chat', 'Нажата кнопка подтверждения');
      end if;
      select * into t from core.transfers where transfer_id = t.transfer_id;
      t := core.fn_execute_transfer(t.transfer_id);
      v_reply := case
        when t.status = 'executed' then 'Платёж принят учебной системой. Баланс обновлён. Реального перевода нет.'
        else coalesce(t.error_message, 'Платёж не выполнен.')
      end;
      v_trace := v_trace || jsonb_build_array(jsonb_build_object(
        'step', v_step_base + jsonb_array_length(v_trace) + 1,
        'type', 'confirmation',
        'description', 'Клиент подтвердил платёж кнопкой',
        'facts', jsonb_build_object(
          'draft_id', t.transfer_id,
          'decision', 'confirmed',
          'status', t.status,
          'amount', t.amount,
          'currency', t.currency,
          'executed_at', t.executed_at,
          'error', t.error_message
        ),
        'source', 'Подтверждение клиента и баланс счёта',
        'at', clock_timestamp()
      ));
      v_sources := v_sources || to_jsonb('Подтверждение клиента и баланс счёта'::text);
    elsif p_data->>'action' = 'cancel' then
      if not exists (select 1 from core.transfer_confirmations where transfer_id = t.transfer_id) then
        perform core.fn_record_confirmation(t.transfer_id, 'declined', 'chat', 'Нажата кнопка отмены');
      else
        update core.transfers
           set status = 'declined',
               error_code = 'USER_DECLINED',
               error_message = 'Клиент отменил платёж'
         where transfer_id = t.transfer_id
           and status = 'pending_confirmation';
      end if;
      select * into t from core.transfers where transfer_id = t.transfer_id;
      v_reply := 'Черновик отменён. Списания нет.';
      v_trace := v_trace || jsonb_build_array(jsonb_build_object(
        'step', v_step_base + jsonb_array_length(v_trace) + 1,
        'type', 'confirmation',
        'description', 'Клиент отменил платёж',
        'facts', jsonb_build_object('draft_id', t.transfer_id, 'decision', 'declined'),
        'at', clock_timestamp()
      ));
    else
      raise exception 'INVALID_DECISION';
    end if;

    update core.web_users set pending = null where user_id = p_user;
    select * into t from core.transfers where transfer_id = (p_data->>'draft_id')::uuid;
    res := jsonb_build_object(
      'status', t.status,
      'reply', v_reply,
      'snapshot', core.web_snapshot(p)
    );
    if drid is not null then
      update core.agent_runs
         set execution_trace = coalesce(execution_trace, '[]'::jsonb) || v_trace,
             status = case
               when t.status = 'executed' then 'completed'
               when t.status in ('declined', 'expired') then 'cancelled'
               else 'failed'
             end,
             final_answer = v_reply,
             result = coalesce(result, '{}'::jsonb) || res,
             finished_at = clock_timestamp()
       where run_id = drid;
    end if;
    update core.web_users set last_result = res where user_id = p_user;
    return res;
  end if;

  if p_action <> 'apply_plan' then
    raise exception 'INVALID_ACTION';
  end if;

  if length(coalesce(p_data->>'message', '')) not between 1 and 1000 then
    raise exception 'INVALID_MESSAGE';
  end if;

  v_intent := p_data->'plan'->>'intent';
  v_peer := nullif(trim(p_data->'plan'->>'peer'), '');
  if v_peer is not null then
    v_peer := nullif(trim(replace(replace(replace(v_peer, '«', ''), '»', ''), '"', '')), '');
    if lower(v_peer) like 'аренд%' then
      v_peer := 'аренда';
    elsif lower(v_peer) like 'постав%' then
      v_peer := 'поставщик';
    end if;
  end if;
  if v_intent is null or v_intent not in ('search','repeat','repeat_forecast','payment','forecast','balance','explain','cancel','clarify','out_of_scope','confirm') then
    raise exception 'INVALID_PLAN';
  end if;

  insert into core.agent_runs(session_id, person_id, user_query, intent, llm_model, llm_location)
  values (
    sid, p, p_data->>'message',
    case v_intent
      when 'search' then 'transaction_search'
      when 'repeat' then 'payment_repeat'
      when 'repeat_forecast' then 'payment_repeat'
      when 'payment' then 'payment_new'
      when 'forecast' then 'forecast'
      else 'other'
    end,
    p_data->>'model', 'external_api'
  )
  returning run_id into rid;

  insert into core.chat_messages(session_id, run_id, role, content)
  values (sid, rid, 'user', p_data->>'message');

  v_trace := v_trace || jsonb_build_array(jsonb_build_object(
    'step', 1,
    'type', 'classify',
    'description', 'Определено намерение запроса',
    'facts', jsonb_build_object('intent', v_intent, 'peer', v_peer),
    'at', clock_timestamp()
  ));

  if v_intent = 'explain' then
    select * into lr
      from core.agent_runs
     where session_id = sid
       and run_id <> rid
       and intent in ('payment_new', 'payment_repeat', 'transaction_search', 'forecast')
       and jsonb_array_length(coalesce(execution_trace, '[]'::jsonb)) > 0
     order by started_at desc
     limit 1;
    if found then
      select coalesce(jsonb_agg(distinct (e->>'source')), '[]'::jsonb)
        into v_sources
        from jsonb_array_elements(coalesce(lr.execution_trace, '[]'::jsonb)) e
       where e ? 'source'
         and e->>'source' is not null;
      v_assumptions := coalesce(lr.assumptions, '[]'::jsonb);
      v_gaps := coalesce(lr.data_gaps, '[]'::jsonb);
      v_explanation := jsonb_build_object(
        'model', lr.llm_model,
        'intent', case lr.intent
          when 'transaction_search' then 'search'
          when 'payment_repeat' then 'repeat'
          when 'payment_new' then 'payment'
          when 'forecast' then 'forecast'
          else lr.intent
        end,
        'sources', v_sources,
        'steps', coalesce(lr.execution_trace, '[]'::jsonb),
        'assumptions', v_assumptions,
        'data_gaps', v_gaps,
        'calculation', 'Показан сохранённый след предыдущего выполнения: шаги, источники, допущения и пробелы в данных.'
      );
      res := jsonb_build_object(
        'status', 'explained',
        'reply', coalesce(lr.final_answer, 'Действий ещё не было.'),
        'explanation', v_explanation
      );
      v_trace := v_trace || jsonb_build_array(jsonb_build_object(
        'step', 2,
        'type', 'explain',
        'description', 'Воспроизведён сохранённый след предыдущего решения',
        'facts', jsonb_build_object('source_run_id', lr.run_id),
        'at', clock_timestamp()
      ));
    else
      v_explanation := coalesce(
        w.last_result->'explanation',
        jsonb_build_object(
          'model', null,
          'intent', null,
          'sources', '[]'::jsonb,
          'steps', '[]'::jsonb,
          'assumptions', '[]'::jsonb,
          'data_gaps', '[]'::jsonb
        )
      );
      v_explanation := jsonb_build_object(
        'model', v_explanation->'model',
        'intent', v_explanation->'intent',
        'sources', coalesce(v_explanation->'sources', '[]'::jsonb),
        'steps', coalesce(v_explanation->'steps', '[]'::jsonb),
        'assumptions', coalesce(v_explanation->'assumptions', '[]'::jsonb),
        'data_gaps', coalesce(v_explanation->'data_gaps', '[]'::jsonb),
        'calculation', coalesce(
          v_explanation->>'calculation',
          'Сохранённый след предыдущего ответа недоступен; показан последний ответ.'
        )
      );
      v_assumptions := v_explanation->'assumptions';
      v_gaps := v_explanation->'data_gaps';
      res := jsonb_build_object(
        'status', 'explained',
        'reply', coalesce(w.last_result->>'reply', 'Действий ещё не было.'),
        'explanation', v_explanation
      );
      v_trace := v_trace || jsonb_build_array(jsonb_build_object(
        'step', 2,
        'type', 'explain',
        'description', 'След предыдущего решения не найден',
        'facts', '{}'::jsonb,
        'at', clock_timestamp()
      ));
    end if;
  elsif v_intent = 'cancel' then
    if w.pending is not null then
      v_decision := public.finpilot_api(p_user, 'decision', jsonb_build_object('draft_id', w.pending, 'action', 'cancel'));
      v_reply := case
        when v_decision->>'status' = 'expired' then 'Срок черновика уже истёк. Платёж не отправлен.'
        when v_decision->>'status' = 'executed' then 'Платёж уже исполнен. Отмена невозможна.'
        else 'Черновик отменён. Списания нет.'
      end;
    else
      v_reply := 'Активного черновика нет. Отменять нечего.';
    end if;
    res := jsonb_build_object('status', 'cancelled', 'reply', v_reply);
    v_trace := v_trace || jsonb_build_array(jsonb_build_object(
      'step', 2,
      'type', 'cancel',
      'description', 'Обработана команда отмены',
      'facts', jsonb_build_object(
        'draft_id', w.pending,
        'had_pending', w.pending is not null,
        'result_status', v_decision->>'status'
      ),
      'at', clock_timestamp()
    ));
  elsif v_intent = 'confirm' then
    res := jsonb_build_object(
      'status', 'clarify',
      'reply', case
        when w.pending is not null then 'Подтвердите точные реквизиты кнопкой на карточке платежа. Текст в чате не отправляет платёж.'
        else 'Активного черновика нет. Сначала подготовьте платёж.'
      end
    );
    v_trace := v_trace || jsonb_build_array(jsonb_build_object(
      'step', 2,
      'type', 'confirmation',
      'description', 'Текстовое подтверждение не исполняет платёж',
      'facts', jsonb_build_object('had_pending', w.pending is not null),
      'at', clock_timestamp()
    ));
  elsif v_intent in ('out_of_scope', 'clarify') then
    res := jsonb_build_object(
      'status', 'clarify',
      'reply', 'Могу найти операцию, подготовить платёж, проверить баланс и прогноз. Уточните банковскую задачу.'
    );
    v_trace := v_trace || jsonb_build_array(jsonb_build_object(
      'step', 2,
      'type', 'clarification',
      'description', 'Запрос вне банковского сценария или требует уточнения',
      'facts', jsonb_build_object('intent', v_intent),
      'at', clock_timestamp()
    ));
  else
    if v_intent = 'payment' then
      v_missing := '[]'::jsonb;
      if v_peer is null then
        v_missing := v_missing || to_jsonb('получатель'::text);
      end if;
      if coalesce(p_data->'plan'->>'amount', '') !~ '^[0-9]{1,7}([.,][0-9]{1,2})?$' then
        v_missing := v_missing || to_jsonb('сумма'::text);
      end if;
      if nullif(trim(p_data->'plan'->>'purpose'), '') is null then
        v_missing := v_missing || to_jsonb('назначение платежа'::text);
      end if;
      if jsonb_array_length(v_missing) > 0 then
        select string_agg(format('%s) %s', ord, val), '; ' order by ord)
          into v_names
          from jsonb_array_elements_text(v_missing) with ordinality as m(val, ord);
        res := jsonb_build_object(
          'status', 'clarify',
          'reply', 'Уточните, пожалуйста: ' || v_names || '.'
        );
        v_trace := v_trace || jsonb_build_array(jsonb_build_object(
          'step', 2,
          'type', 'clarification',
          'description', 'Запрошены все недостающие реквизиты платежа',
          'facts', jsonb_build_object('missing', v_missing),
          'at', clock_timestamp()
        ));
      end if;
    elsif v_intent in ('search', 'repeat', 'repeat_forecast') and v_peer is null then
      res := jsonb_build_object(
        'status', 'clarify',
        'reply', 'Уточните контрагента: название, категорию «аренда» или «поставщик».'
      );
      v_trace := v_trace || jsonb_build_array(jsonb_build_object(
        'step', 2,
        'type', 'clarification',
        'description', 'Не указан контрагент',
        'facts', jsonb_build_object('intent', v_intent),
        'at', clock_timestamp()
      ));
    end if;

    if res = '{}'::jsonb and v_intent in ('search', 'repeat', 'repeat_forecast', 'payment') then
      select count(*) into matches
        from core.counterparties
       where (replace(replace(replace(name, '«', ''), '»', ''), '"', '') ilike '%' || replace(replace(v_peer, '%', ''), '_', '') || '%'
              or (v_peer = 'аренда' and category = 'landlord')
              or (v_peer = 'поставщик' and category = 'supplier'));
      if matches <> 1 then
        if matches = 0 then
          res := jsonb_build_object(
            'status', 'clarify',
            'reply', 'Контрагент не найден. Уточните название или категорию: аренда, поставщик, бюджет.'
          );
        else
          select string_agg(name, ', ' order by name)
            into v_names
            from (
              select name
                from core.counterparties
               where (replace(replace(replace(name, '«', ''), '»', ''), '"', '') ilike '%' || replace(replace(v_peer, '%', ''), '_', '') || '%'
                      or (v_peer = 'аренда' and category = 'landlord')
                      or (v_peer = 'поставщик' and category = 'supplier'))
               order by name
               limit 5
            ) x;
          res := jsonb_build_object(
            'status', 'clarify',
            'reply', 'Уточните получателя. Найдено несколько: ' || coalesce(v_names, 'несколько контрагентов') || '.'
          );
        end if;
        v_trace := v_trace || jsonb_build_array(jsonb_build_object(
          'step', jsonb_array_length(v_trace) + 1,
          'type', 'clarification',
          'description', 'Уточнение контрагента',
          'facts', jsonb_build_object('peer', v_peer, 'matches', matches, 'candidates', v_names),
          'at', clock_timestamp()
        ));
      else
        select * into cp
          from core.counterparties
         where replace(replace(replace(name, '«', ''), '»', ''), '"', '') ilike '%' || replace(replace(v_peer, '%', ''), '_', '') || '%'
            or (v_peer = 'аренда' and category = 'landlord')
            or (v_peer = 'поставщик' and category = 'supplier')
         limit 1;

        select coalesce(jsonb_agg(q order by q.op_time desc), '[]')
          into items
          from (
            select * from core.fn_find_transactions(p, cp.name, null, null, CASE WHEN v_intent='search' THEN NULL ELSE 'out' END, true, 10)
            union all
            select * from core.fn_find_transactions('a0000000-0000-4000-8000-000000000001'::uuid, cp.name, null, null, CASE WHEN v_intent='search' THEN NULL ELSE 'out' END, true, 10)
            where p <> 'a0000000-0000-4000-8000-000000000001'::uuid
            union all
            select * from core.fn_find_transactions((SELECT person_id FROM core.web_frontend_fixture WHERE key='frontend-v1'), cp.name, null, null, CASE WHEN v_intent='search' THEN NULL ELSE 'out' END, true, 10)
            where p <> (SELECT person_id FROM core.web_frontend_fixture WHERE key='frontend-v1')
          ) q;

        if v_intent = 'search' then
          if jsonb_array_length(items) = 0 then
            res := jsonb_build_object(
              'status', 'empty',
              'reply', 'Операций этому получателю не найдено. Могу уточнить период, изменить название контрагента или подготовить платёж вручную.'
            );
            v_trace := v_trace || jsonb_build_array(jsonb_build_object(
              'step', jsonb_array_length(v_trace) + 1,
              'type', 'search',
              'description', 'Поиск операций по контрагенту',
              'facts', jsonb_build_object('counterparty', cp.name, 'found', 0, 'period', 'вся история'),
              'at', clock_timestamp()
            ));
          else
            res := jsonb_build_object(
              'status', 'found',
              'reply', 'Найдены операции: ' || cp.name || '. Последняя: '
                       || (items->0->>'amount') || ' ' || (items->0->>'currency')
                       || ', ' || (items->0->>'purpose') || ' от '
                       || to_char((items->0->>'op_time')::timestamptz, 'DD.MM.YYYY')
                       || '. Источник: ' || coalesce(items->0->>'source_ref', 'выписка по счёту') || '.',
              'transactions', items
            );
            v_trace := v_trace || jsonb_build_array(jsonb_build_object(
              'step', jsonb_array_length(v_trace) + 1,
              'type', 'search',
              'description', 'Поиск операций по контрагенту',
              'facts', jsonb_build_object(
                'counterparty', cp.name,
                'found', jsonb_array_length(items),
                'last_amount', items->0->>'amount',
                'last_date', items->0->>'op_time',
                'source', items->0->>'source_ref'
              ),
              'source', items->0->>'source_ref',
              'at', clock_timestamp()
            ));
            v_sources := v_sources || to_jsonb(coalesce(items->0->>'source_ref', 'Выписка по счёту'));
          end if;
        elsif v_intent in ('repeat', 'repeat_forecast') and jsonb_array_length(items) = 0 then
          res := jsonb_build_object(
            'status', 'clarify',
            'reply', 'Нет исходной операции для повтора. Уточните период или другого получателя.'
          );
          v_trace := v_trace || jsonb_build_array(jsonb_build_object(
            'step', jsonb_array_length(v_trace) + 1,
            'type', 'search',
            'description', 'Нет исходной операции для повтора',
            'facts', jsonb_build_object('counterparty', cp.name, 'found', 0),
            'at', clock_timestamp()
          ));
        else
          select * into ca
            from core.counterparty_accounts
           where counterparty_id = cp.counterparty_id
             and is_default
           limit 1;
          if not found then
            select * into ca
              from core.counterparty_accounts
             where counterparty_id = cp.counterparty_id
             order by counterparty_account_id
             limit 1;
          end if;
          if ca.counterparty_account_id is null then
            res := jsonb_build_object(
              'status', 'error',
              'reply', 'У получателя не указаны реквизиты для платежа.'
            );
            v_trace := v_trace || jsonb_build_array(jsonb_build_object(
              'step', jsonb_array_length(v_trace) + 1,
              'type', 'validation',
              'description', 'У контрагента нет счёта для платежа',
              'facts', jsonb_build_object('counterparty', cp.name),
              'at', clock_timestamp()
            ));
          end if;

          if res = '{}'::jsonb and v_intent in ('repeat', 'repeat_forecast') then
            select * into src
              from core.transfers
             where transfer_id = (items->0->>'transfer_id')::uuid;
            SELECT * INTO own FROM core.accounts WHERE person_id=p AND currency=src.currency AND status='open' ORDER BY is_primary DESC LIMIT 1;
            IF NOT FOUND THEN RAISE EXCEPTION 'ACCOUNT_CURRENCY_NOT_AVAILABLE'; END IF;
            aid:=own.account_id; v_balance:=own.balance;
            v_amount := src.amount;
            v_purpose := src.purpose;
            v_trace := v_trace || jsonb_build_array(jsonb_build_object(
              'step', jsonb_array_length(v_trace) + 1,
              'type', 'search',
              'description', 'Найдена исходная операция для повтора',
              'facts', jsonb_build_object(
                'counterparty', cp.name,
                'found', jsonb_array_length(items),
                'source_transfer_id', src.transfer_id,
                'amount', src.amount,
                'purpose', src.purpose,
                'source', items->0->>'source_ref'
              ),
              'source', items->0->>'source_ref',
              'at', clock_timestamp()
            ));
            v_sources := v_sources || to_jsonb(coalesce(items->0->>'source_ref', 'Выписка по счёту'));
          elsif res = '{}'::jsonb then
            v_amount := replace(p_data->'plan'->>'amount', ',', '.')::numeric;
            v_purpose := nullif(trim(p_data->'plan'->>'purpose'), '');
          end if;

          if res = '{}'::jsonb then
            if v_amount is null or v_amount <= 0 or v_amount > v_balance then
              res := jsonb_build_object(
                'status', 'error',
                'reply', 'Недостаточно средств или некорректная сумма. Платёж не подготовлен.'
              );
              v_trace := v_trace || jsonb_build_array(jsonb_build_object(
                'step', jsonb_array_length(v_trace) + 1,
                'type', 'validation',
                'description', 'Проверка суммы и баланса',
                'facts', jsonb_build_object('amount', v_amount, 'balance', v_balance, 'ok', false),
                'at', clock_timestamp()
              ));
            else
              if w.pending is not null then
                perform public.finpilot_api(p_user, 'decision', jsonb_build_object('draft_id', w.pending, 'action', 'cancel'));
              end if;
              insert into core.transfers(
                person_id, own_account_id, direction, counterparty_id, counterparty_account_id,
                amount, currency, purpose, category, based_on_transfer_id, run_id
              )
              values (
                p, aid, 'out', cp.counterparty_id, ca.counterparty_account_id,
                v_amount, own.currency, v_purpose,
                case cp.category
                  when 'landlord' then 'rent'
                  when 'customer' then 'customer'
                  when 'employee' then 'salary'
                  when 'budget' then 'tax'
                  when 'supplier' then 'supplier'
                  else 'other'
                end,
                src.transfer_id, rid
              )
              returning * into t;
              t := core.fn_request_confirmation(t.transfer_id, interval '10 minutes', rid);
              select * into own from core.accounts where account_id = t.own_account_id;
              if t.status = 'blocked' then
                res := jsonb_build_object('status', 'blocked', 'reply', t.error_message);
                v_trace := v_trace || jsonb_build_array(jsonb_build_object(
                  'step', jsonb_array_length(v_trace) + 1,
                  'type', 'fraud_check',
                  'description', 'Платёж заблокирован антифродом',
                  'facts', jsonb_build_object('code', t.error_code, 'message', t.error_message),
                  'source', 'Правила антифрода',
                  'at', clock_timestamp()
                ));
                v_sources := v_sources || to_jsonb('Правила антифрода'::text);
              else
                update core.web_users set pending = t.transfer_id where user_id = p_user;
                v_draft := jsonb_build_object(
                  'id', t.transfer_id,
                  'recipient', cp.name,
                  'account', ca.iban_masked,
                  'bank', ca.bank_name,
                  'source_account', own.label,
                  'source_iban', own.iban_masked,
                  'amount', t.amount,
                  'currency', t.currency,
                  'purpose', t.purpose,
                  'expires_at', t.confirmation_expires_at
                );
                res := jsonb_build_object(
                  'status', 'draft',
                  'reply', 'Черновик подготовлен. Проверьте реквизиты и подтвердите действие на карточке.',
                  'draft', v_draft
                );
                v_trace := v_trace || jsonb_build_array(jsonb_build_object(
                  'step', jsonb_array_length(v_trace) + 1,
                  'type', 'draft',
                  'description', 'Подготовлен черновик платежа',
                  'facts', jsonb_build_object(
                    'draft_id', t.transfer_id,
                    'recipient', cp.name,
                    'amount', t.amount,
                    'currency', t.currency,
                    'source_account', own.label,
                    'recipient_iban', ca.iban_masked,
                    'purpose', t.purpose,
                    'expires_at', t.confirmation_expires_at
                  ),
                  'source', 'Реквизиты контрагента и баланс счёта',
                  'at', clock_timestamp()
                ));
                v_sources := v_sources || to_jsonb('Реквизиты контрагента и баланс счёта'::text);
              end if;
            end if;
          end if;
        end if;
      end if;
    elsif res = '{}'::jsonb and v_intent = 'balance' then
      res := jsonb_build_object(
        'status', 'ok',
        'reply', 'Баланс счетов: ' || (SELECT string_agg(balance::text||' '||currency||' («'||label||'»)', '; ' ORDER BY is_primary DESC,currency) FROM core.accounts WHERE person_id=p)
      );
      v_trace := v_trace || jsonb_build_array(jsonb_build_object(
        'step', 2,
        'type', 'balance',
        'description', 'Получен текущий баланс',
        'facts', jsonb_build_object('balance', v_balance, 'account', own.label, 'currency', own.currency),
        'source', 'Баланс счёта',
        'at', clock_timestamp()
      ));
      v_sources := v_sources || to_jsonb('Баланс счёта'::text);
    end if;

    if own.currency='BYN' and v_intent in ('forecast', 'repeat_forecast') and (v_intent = 'forecast' or res->>'status' = 'draft') then
      lastday := (date_trunc('month', current_date) + interval '1 month - 1 day')::date;
      select coalesce(sum(amount) filter (where direction = 'out'), 0),
             coalesce(sum(amount) filter (where direction = 'in'), 0)
        into outgoing, incoming
        from core.fn_upcoming_cashflow(v_schedule_person, lastday);

      v_gaps := '[]'::jsonb;
      if not exists (select 1 from core.scheduled_payments where person_id = v_schedule_person and is_active) then
        v_gaps := v_gaps || to_jsonb('Нет предстоящих платежей в системе.'::text);
      end if;
      if not exists (
        select 1 from core.transfers
         where person_id IN (p, 'a0000000-0000-4000-8000-000000000001'::uuid) and direction = 'in' and status = 'executed'
           and executed_at >= now() - interval '90 days'
      ) then
        v_gaps := v_gaps || to_jsonb('Нет истории поступлений за последние 90 дней.'::text);
      end if;
      if not exists (
        select 1 from core.transfers
         where person_id IN (p, 'a0000000-0000-4000-8000-000000000001'::uuid) and direction = 'out' and status = 'executed'
           and executed_at >= now() - interval '30 days'
      ) then
        v_gaps := v_gaps || to_jsonb('Нет истории регулярных расходов за последние 30 дней.'::text);
      end if;

      v_assumptions := jsonb_build_array(
        'Ожидаемые поступления не учитываются как гарантированные.',
        'Неизвестные расходы могут уменьшить остаток.'
      );

      forecast := jsonb_build_object(
        'balance', v_balance,
        'currency', own.currency,
        'planned_out', outgoing,
        'expected_in', incoming,
        'new_payment', coalesce(v_amount, 0),
        'end', v_balance - outgoing - coalesce(v_amount, 0),
        'until', lastday,
        'assumptions', v_assumptions,
        'data_gaps', v_gaps
      );
      res := res || jsonb_build_object(
        'forecast', forecast,
        'reply', coalesce(res->>'reply', 'Прогноз рассчитан по данным базы.')
                 || ' До ' || to_char(lastday, 'DD.MM.YYYY')
                 || ': известные списания ' || outgoing
                 || ' ' || own.currency || ', ожидаемые поступления ' || incoming
                 || ' ' || own.currency || ', новый платёж ' || coalesce(v_amount, 0)
                 || ' ' || own.currency || '. Прогнозируемый остаток: '
                 || (v_balance - outgoing - coalesce(v_amount, 0)) || ' ' || own.currency || '.'
      );
      v_trace := v_trace || jsonb_build_array(jsonb_build_object(
        'step', jsonb_array_length(v_trace) + 1,
        'type', 'forecast',
        'description', 'Рассчитан финансовый прогноз',
        'facts', jsonb_build_object(
          'balance', v_balance,
          'currency', own.currency,
          'planned_out', outgoing,
          'expected_in', incoming,
          'new_payment', coalesce(v_amount, 0),
          'projected_balance', v_balance - outgoing - coalesce(v_amount, 0),
          'until', lastday,
          'data_gaps', v_gaps
        ),
        'source', 'Плановые платежи и баланс счёта',
        'at', clock_timestamp()
      ));
      v_sources := v_sources || to_jsonb('Плановые платежи и баланс счёта'::text);
    end if;
  end if;

  res := res || jsonb_build_object(
    'run_id', rid,
    'snapshot', core.web_snapshot(p),
    'explanation', coalesce(
      v_explanation,
      jsonb_build_object(
        'model', p_data->>'model',
        'intent', v_intent,
        'sources', v_sources,
        'steps', v_trace,
        'assumptions', v_assumptions,
        'data_gaps', v_gaps,
        'calculation', case
          when forecast is null then 'Ответ сформирован по данным базы; платежи подтверждаются только кнопкой и исполняются backend.'
          else 'Прогнозируемый остаток = баланс − известные списания − новый платёж. Ожидаемые поступления показаны отдельно и не считаются гарантированными.'
        end
      )
    )
  );

  update core.chat_sessions
     set state = case
           when res->>'status' = 'clarify'
                and v_intent in ('payment', 'repeat', 'repeat_forecast', 'search')
             then coalesce(p_data->'plan', '{}'::jsonb)
           else '{}'::jsonb
         end,
         last_active_at = now()
   where session_id = sid;

  update core.agent_runs
     set status = case
           when res->>'status' = 'draft' then 'awaiting_confirmation'
           when res->>'status' = 'clarify'
                and v_intent in ('payment', 'repeat', 'repeat_forecast', 'search') then 'awaiting_clarification'
           when res->>'status' in ('error', 'blocked') then 'failed'
           else 'completed'
         end,
         final_answer = res->>'reply',
         result = res,
         execution_trace = v_trace,
         assumptions = v_assumptions,
         data_gaps = v_gaps,
         finished_at = case
           when res->>'status' = 'draft' then null
           when res->>'status' = 'clarify'
                and v_intent in ('payment', 'repeat', 'repeat_forecast', 'search') then null
           else now()
         end
   where run_id = rid;

  insert into core.chat_messages(session_id, run_id, role, content)
  values (sid, rid, 'assistant', res->>'reply');

  update core.web_users set last_result = res where user_id = p_user;

  return res;
end
$function$
;
REVOKE ALL ON FUNCTION core.web_bootstrap(uuid),core.web_snapshot(uuid),public.finpilot_api(uuid,text,jsonb) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.finpilot_api(uuid,text,jsonb) TO service_role;
