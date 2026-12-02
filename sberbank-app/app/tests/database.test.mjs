import { test } from "node:test";
import assert from "node:assert/strict";
import { readFile, readdir } from "node:fs/promises";
import { PGlite } from "@electric-sql/pglite";
const migrations = new URL("../../../supabase/migrations/", import.meta.url);
const db = new PGlite();
await db.exec(
  "CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role; CREATE SCHEMA auth; CREATE TABLE auth.users(id uuid PRIMARY KEY);",
);
for (const f of (await readdir(migrations)).sort()) {
  try {
    await db.exec(await readFile(new URL(f, migrations), "utf8"));
  } catch (e) {
    console.error("MIGRATION", f, e.message, e.position, e.where);
    process.exit(1);
  }
}
const user = "12345678-1234-4234-8234-123456789abc",
  other = "12345678-1234-4234-8234-123456789abd";
await db.query("INSERT INTO auth.users VALUES($1),($2)", [user, other]);
const call = async (action, data = {}, uid = user) =>
  (
    await db.query("SELECT public.finpilot_api($1,$2,$3) AS result", [
      uid,
      action,
      JSON.stringify(data),
    ])
  ).rows[0].result;
const plan = async (intent, peer = "", amount = null, purpose = null) =>
  call("apply_plan", {
    message: "Тест банковского запроса",
    plan: { intent, peer, amount, purpose },
    model: "test-stub",
  });
await test("Each visitor gets an isolated persistent account", async () => {
  const a = await call("dashboard"),
    b = await call("dashboard", {}, other);
  assert.equal(a.accounts[0].balance, 18450.75);
  assert.notEqual(a.accounts[0].id, b.accounts[0].id);
  assert.equal((await call("dashboard")).accounts[0].id, a.accounts[0].id);
  assert.ok(a.operations.length > 0);
});
await test("Search resolves the named recipient", async () => {
  const r = await plan("search", "Альфа");
  assert.equal(r.status, "found");
  assert.ok(r.transactions.length > 0);
  assert.ok(r.transactions.every((t) => t.counterparty_name.includes("Альфа")));
});
await test("Unknown recipient clarifies instead of guessing", async () => {
  assert.equal((await plan("repeat", "НетТакого")).status, "clarify");
});
await test("Forecast uses persisted account balance", async () => {
  const r = await plan("forecast");
  assert.equal(r.forecast.balance, 18450.75);
  assert.equal(r.forecast.end, r.forecast.balance - r.forecast.planned_out);
});
await test("Repeat plus forecast prepares exact historical payload", async () => {
  const r = await plan("repeat_forecast", "Альфа");
  assert.equal(r.status, "draft");
  assert.ok(r.draft.amount > 0);
  assert.equal(r.forecast.new_payment, r.draft.amount);
  assert.equal(r.snapshot.accounts[0].balance, 18450.75);
});
await test("Explicit approval debits once and retries are idempotent", async () => {
  const r = await plan("repeat", "Альфа");
  assert.equal(r.status, "draft");
  const d = { draft_id: r.draft.id, action: "approve" },
    a = await call("decision", d),
    b = await call("decision", d);
  assert.equal(a.status, "executed");
  assert.equal(a.snapshot.accounts[0].balance, 18450.75 - r.draft.amount);
  assert.equal(a.snapshot.accounts[0].balance, b.snapshot.accounts[0].balance);
  assert.equal(
    (await call("dashboard", {}, other)).accounts[0].balance,
    18450.75,
  );
});
await test("Another visitor cannot approve a draft", async () => {
  const r = await plan("repeat", "Альфа");
  await assert.rejects(
    call("decision", { draft_id: r.draft.id, action: "approve" }, other),
  );
});
await test("Cancellation never changes the balance", async () => {
  const before = await call("dashboard"),
    r = await plan("repeat", "аренда");
  assert.equal(r.status, "draft");
  const a = await call("decision", { draft_id: r.draft.id, action: "cancel" });
  assert.equal(a.status, "declined");
  assert.equal(a.snapshot.accounts[0].balance, before.accounts[0].balance);
});
await test("Expired draft cannot debit", async () => {
  const r = await plan("repeat", "Альфа");
  await db.query(
    "UPDATE core.transfers SET confirmation_expires_at=now()-interval '1 second' WHERE transfer_id=$1",
    [r.draft.id],
  );
  const a = await call("decision", { draft_id: r.draft.id, action: "approve" });
  assert.equal(a.status, "expired");
});
await test("New payment validates amount and purpose", async () => {
  assert.equal(
    (await plan("payment", "Альфа", "-1", "Оплата")).status,
    "clarify",
  );
  const r = await plan("payment", "Альфа", "100", "Оплата поставки");
  assert.equal(r.status, "draft");
  assert.equal(r.draft.amount, 100);
});
await test("Audit contains confirmations for the current visitor", async () => {
  const r = await call("audit");
  assert.ok(r.events.length > 0);
  assert.ok(r.events.some((e) => e.event.includes("confirmation")));
});
await test("Browser database roles cannot call privileged RPC", async () => {
  for (const role of ["anon", "authenticated"]) {
    await db.exec("SET ROLE " + role);
    await assert.rejects(call("dashboard"));
    await db.exec("RESET ROLE");
  }
});
await db.close();
