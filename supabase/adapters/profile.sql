BEGIN;
-- Apply to the provided preloaded bank project AFTER existing-bank.sql.
-- Adds the visitor's real profile (name, UNP, phone) from core.persons to the
-- web snapshot so the interface shows database values instead of placeholders.
-- Rollback: re-apply the CREATE FUNCTION core.web_snapshot body from existing-bank.sql.
DO $$ BEGIN
 IF to_regprocedure('public.finpilot_api(uuid,text,jsonb)') IS NULL THEN
  RAISE EXCEPTION 'Apply adapters/existing-bank.sql first';
 END IF;
END $$;

CREATE OR REPLACE FUNCTION core.web_snapshot(p uuid) RETURNS jsonb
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

REVOKE ALL ON FUNCTION core.web_snapshot(uuid) FROM PUBLIC,anon,authenticated;
COMMIT;
