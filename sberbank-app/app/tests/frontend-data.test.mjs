import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {PGlite} from '@electric-sql/pglite';
import * as frontend from '../src/data/mock.ts';
const root=new URL('../../../',import.meta.url);
const db=new PGlite();
const read=path=>readFile(new URL(path,root),'utf8');
try {
 await db.exec('CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role; CREATE SCHEMA auth; CREATE TABLE auth.users(id uuid PRIMARY KEY);');
 await db.exec(await read('supabase/migrations/202612020001_bank_core.sql'));
 await db.exec("ALTER TABLE core.accounts ADD COLUMN label text NOT NULL DEFAULT 'Расчётный счёт', ADD COLUMN account_type text NOT NULL DEFAULT 'checking'; ALTER TABLE core.agent_runs ADD COLUMN execution_trace jsonb DEFAULT '[]', ADD COLUMN assumptions jsonb DEFAULT '[]', ADD COLUMN data_gaps jsonb DEFAULT '[]';");
 const source=await read('bd/script2bank_core.sql');
 await db.exec(source.slice(source.indexOf('-- ---- Демо-сценарий из ТЗ:'),source.indexOf('-- Права на то, что создано выше')));
 await db.exec(await read('supabase/adapters/existing-bank.sql'));
 const oldUser='12345678-1234-4234-8234-123456789abc';
 await db.query('INSERT INTO auth.users VALUES($1)',[oldUser]);
 const call=async (user,action,data={})=>(await db.query('SELECT public.finpilot_api($1,$2,$3) AS r',[user,action,JSON.stringify(data)])).rows[0].r;
 const plan=(intent,peer)=>({message:'Тест',model:'test',plan:{intent,peer,amount:null,purpose:null}});
 const draft=await call(oldUser,'apply_plan',plan('repeat','аренда'));
 await call(oldUser,'decision',{draft_id:draft.draft.id,action:'approve'});
 const oldBalance=(await call(oldUser,'dashboard')).accounts[0].balance;
 await db.exec(await read('supabase/adapters/import-frontend-data.sql'));
 await db.exec(await read('supabase/adapters/frontend-data-api.sql'));
 await test('Dataset upgrade preserves existing payments and applies the new baseline once',async()=>{
  const a=await call(oldUser,'dashboard'), b=await call(oldUser,'dashboard');
  assert.equal(a.accounts.length,3); assert.equal(a.accounts.find(x=>x.currency==='BYN').balance,148320.55+(oldBalance-18450.75));
  assert.deepEqual(a.accounts,b.accounts); assert.ok(a.operations.some(x=>x.id===draft.draft.id));
 });
 const user='22345678-1234-4234-8234-123456789abc';await db.query('INSERT INTO auth.users VALUES($1)',[user]);
 const a=await call(user,'dashboard');
 await test('Every financial frontend fixture is available from the same database snapshot',()=>{
  for(const account of frontend.accounts){const x=a.accounts.find(x=>x.currency===account.currency);assert.equal(x.balance,account.balance);assert.equal(x.number,account.number);}
  for(const op of frontend.operations){assert.ok(a.operations.some(x=>x.counterparty===op.counterparty&&x.amount===op.amount&&x.currency===op.currency&&x.purpose===op.purpose));}
  for(const doc of frontend.documents)assert.ok(a.documents.some(x=>x.id==='frontend:'+doc.id&&x.amount===doc.amount&&x.counterparty===doc.counterparty));
  assert.deepEqual(a.catalog,JSON.parse(JSON.stringify(frontend)));assert.equal(a.profile.name,frontend.company.name);
 });
 await test('AI search reads the displayed debit and credit transactions',async()=>{
  const out=await call(user,'apply_plan',plan('search','БелСтройМонтаж'));assert.equal(out.status,'found');assert.equal(Number(out.transactions[0].amount),4250);
  const incoming=await call(user,'apply_plan',plan('search','Монолит'));assert.equal(incoming.status,'found');assert.equal(incoming.transactions[0].direction,'in');assert.equal(Number(incoming.transactions[0].amount),12300);
 });
 await test('Repeating a USD operation debits the USD account only',async()=>{
  const r=await call(user,'apply_plan',plan('repeat','Shenzhen'));assert.equal(r.status,'draft');assert.equal(r.draft.currency,'USD');assert.equal(r.draft.amount,5600);
  const done=await call(user,'decision',{draft_id:r.draft.id,action:'approve'});assert.equal(done.status,'executed');
  const b=await call(user,'dashboard');assert.equal(b.accounts.find(x=>x.currency==='USD').balance,6880);assert.equal(b.accounts.find(x=>x.currency==='BYN').balance,148320.55);
 });
 await test('A repeated import does not duplicate records or reset a visitor balance',async()=>{
  await db.exec(await read('supabase/adapters/import-frontend-data.sql'));
  const b=await call(user,'dashboard');assert.equal(b.accounts.find(x=>x.currency==='USD').balance,6880);
  const count=(await db.query("SELECT count(*)::int AS n FROM core.transfers WHERE idempotency_key LIKE 'frontend-v1:%'")).rows[0].n;assert.equal(count,8);
  assert.equal((await db.query("SELECT has_table_privilege('authenticated','core.web_frontend_fixture','SELECT') AS allowed")).rows[0].allowed,false);
 });
} catch(e){console.error(e.message,e.where||'');process.exitCode=1;} finally {await db.close();}
