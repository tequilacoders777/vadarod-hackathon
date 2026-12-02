DO $$
DECLARE cp uuid;
BEGIN
 SELECT counterparty_id INTO cp FROM core.counterparties WHERE name='ООО «Ромашка»' LIMIT 1;
 IF cp IS NULL THEN
  INSERT INTO core.counterparties(kind,name,category,first_seen_at,notes)
  VALUES ('legal_entity','ООО «Ромашка»','supplier',current_date,'Учебный контрагент FinPilot. Синтетические реквизиты; реальные переводы не выполняются.')
  RETURNING counterparty_id INTO cp;
 END IF;
 IF NOT EXISTS (SELECT 1 FROM core.counterparty_accounts WHERE counterparty_id=cp) THEN
  INSERT INTO core.counterparty_accounts(counterparty_account_id,counterparty_id,iban_masked,bank_name,is_default)
  VALUES(gen_random_uuid(),cp,'BY00••••••••••••••••••••0109','Синтетический банк',true);
 END IF;
END $$;
