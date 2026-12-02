import { useEffect, useRef, useState } from "react";
import { Sparkles, Send } from "lucide-react";
import { useBank, type BankReply } from "../lib/bank";
import { formatMoney } from "../lib/format";
interface Msg {
  id: number;
  from: "me" | "agent";
  text: string;
  result?: BankReply;
}
const suggestions = [
  "Найди последний платёж ООО «Альфа»",
  "Повтори последний платёж за аренду и проверь, хватит ли денег до конца месяца",
  "Какой баланс?",
];
export function AgentScreen() {
  const bank = useBank(),
    [list, setList] = useState<Msg[]>([
      {
        id: 0,
        from: "agent",
        text: "Здравствуйте! Я FinPilot. Могу найти операцию, подготовить платёж и проверить будущий остаток. Работаю с вашей учебной базой. Любой платёж требует подтверждения на карточке.",
      },
    ]);
  const [input, setInput] = useState(""),
    [busy, setBusy] = useState(false),
    [error, setError] = useState(""),
    [events, setEvents] = useState<unknown[] | null>(null);
  const end = useRef<HTMLDivElement>(null),
    lock = useRef(false);
  useEffect(
    () => end.current?.scrollIntoView({ behavior: "smooth" }),
    [list, busy],
  );
  const push = (from: Msg["from"], text: string, result?: BankReply) =>
    setList((l) => [...l, { id: Date.now() + l.length, from, text, result }]);
  const send = async (text: string) => {
    if (!text.trim() || lock.current) return;
    lock.current = true;
    setBusy(true);
    setError("");
    push("me", text.trim());
    setInput("");
    try {
      const r = await bank.chat(text.trim());
      push("agent", r.reply, r);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Сервис недоступен.");
    } finally {
      setBusy(false);
      lock.current = false;
    }
  };
  const decide = async (action: "approve" | "cancel") => {
    if (!bank.pending || lock.current) return;
    lock.current = true;
    setBusy(true);
    setError("");
    try {
      const r = await bank.decide(bank.pending.id, action);
      push("agent", r.reply, r);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Не удалось получить статус.");
    } finally {
      setBusy(false);
      lock.current = false;
    }
  };
  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <header className="flex shrink-0 items-center gap-3 border-b border-[#e4e8eb] bg-white px-4 py-3">
        <span className="flex h-10 w-10 items-center justify-center rounded-full bg-gradient-to-br from-[#67d4de] to-[#107f8c] text-white">
          <Sparkles size={20} />
        </span>
        <div>
          <h1 className="font-display text-[17px] font-semibold">
            ИИ-агент FinPilot
          </h1>
          <p className="text-[14px] text-[#7d838a]">
            GPT-4.1 mini · учебная база
          </p>
        </div>
      </header>
      <div
        className="flex-1 overflow-y-auto no-scrollbar p-4"
        role="log"
        aria-live="polite"
      >
        {list.map((m) => (
          <div
            key={m.id}
            className={`mb-3 flex ${m.from === "me" ? "justify-end" : "justify-start"}`}
          >
            <div
              className={`max-w-[92%] whitespace-pre-line rounded-2xl px-4 py-3 text-[16px] leading-6 ${m.from === "me" ? "rounded-br-md bg-[#107f8c] text-white" : "rounded-bl-md bg-white text-[#181c1d]"}`}
            >
              {m.text}
              {m.result?.forecast && (
                <dl className="mt-3 grid grid-cols-2 gap-2 border-t pt-3 text-[14px]">
                  <dt>Баланс</dt>
                  <dd>{formatMoney(m.result.forecast.balance, "BYN")}</dd>
                  <dt>Известные расходы</dt>
                  <dd>{formatMoney(m.result.forecast.planned_out, "BYN")}</dd>
                  <dt>Новый платёж</dt>
                  <dd>{formatMoney(m.result.forecast.new_payment, "BYN")}</dd>
                  <dt>Прогноз остатка</dt>
                  <dd>{formatMoney(m.result.forecast.end, "BYN")}</dd>
                  <p className="col-span-2 text-[#7d838a]">
                    {m.result.forecast.assumptions.join(" ")}
                  </p>
                </dl>
              )}
              {!!m.result?.explanation && (
                <details className="mt-3 text-[14px]">
                  <summary className="cursor-pointer text-[#107f8c]">
                    Источники и расчёт
                  </summary>
                  <pre className="mt-2 whitespace-pre-wrap break-words text-[14px]">
                    {JSON.stringify(m.result.explanation, null, 2)}
                  </pre>
                </details>
              )}
            </div>
          </div>
        ))}
        {list.length === 1 && (
          <div className="flex flex-wrap gap-2">
            {suggestions.map((s) => (
              <button
                key={s}
                disabled={busy}
                onClick={() => send(s)}
                className="rounded-2xl border border-[#d0e6e9] bg-white px-3 py-2 text-left text-[14px] text-[#107f8c] disabled:opacity-50"
              >
                {s}
              </button>
            ))}
          </div>
        )}
        {bank.pending && (
          <section
            className="my-4 rounded-2xl border border-[#107f8c] bg-white p-4"
            aria-label="Подтверждение платежа"
          >
            <h2 className="font-semibold">Проверьте черновик</h2>
            <dl className="mt-3 space-y-2 text-[14px]">
              <dt>Получатель</dt>
              <dd>{bank.pending.recipient}</dd>
              <dt>Счёт получателя</dt>
              <dd>{bank.pending.account}</dd>
              <dt>Банк</dt>
              <dd>{bank.pending.bank}</dd>
              <dt>Сумма</dt>
              <dd className="text-[20px] font-semibold">
                {formatMoney(bank.pending.amount, bank.pending.currency)}
              </dd>
              <dt>Назначение</dt>
              <dd>{bank.pending.purpose}</dd>
              <dt>Действует до</dt>
              <dd>
                {new Date(bank.pending.expires_at).toLocaleTimeString("ru-RU")}
              </dd>
            </dl>
            <p className="my-3 text-[14px] text-[#7d838a]">
              Учебный платёж. Подтверждение изменит баланс в вашей демо-базе.
            </p>
            <div className="flex gap-2">
              <button
                disabled={busy}
                onClick={() => decide("approve")}
                className="rounded-xl bg-[#107f8c] p-3 text-[14px] text-white disabled:opacity-50"
              >
                Подтвердить
              </button>
              <button
                disabled={busy}
                onClick={() => decide("cancel")}
                className="rounded-xl border p-3 text-[14px]"
              >
                Отменить
              </button>
            </div>
          </section>
        )}
        {busy && (
          <p role="status" className="my-3 text-[14px] text-[#107f8c]">
            Обрабатываю запрос…
          </p>
        )}
        {error && (
          <p
            role="alert"
            className="my-3 rounded-xl bg-[#fdeaed] p-3 text-[14px] text-[#db1237]"
          >
            {error}
          </p>
        )}
        <button
          className="my-3 text-[14px] text-[#107f8c]"
          onClick={async () => {
            try {
              setEvents(await bank.audit());
            } catch (e) {
              setError(e instanceof Error ? e.message : "Журнал недоступен.");
            }
          }}
        >
          Журнал действий
        </button>
        {events && (
          <pre className="whitespace-pre-wrap break-words text-[14px]">
            {JSON.stringify(events, null, 2)}
          </pre>
        )}
        <div ref={end} />
      </div>
      <form
        className="flex shrink-0 items-center gap-2 border-t border-[#e4e8eb] bg-white p-3"
        onSubmit={(e) => {
          e.preventDefault();
          send(input);
        }}
      >
        <label className="sr-only" htmlFor="agent-message">
          Запрос агенту
        </label>
        <input
          id="agent-message"
          value={input}
          onChange={(e) => setInput(e.target.value)}
          maxLength={1000}
          placeholder="Запрос агенту…"
          className="h-11 w-full rounded-full bg-[#f2f4f7] px-4 text-[16px] outline-none"
        />
        <button
          type="submit"
          disabled={busy || !input.trim()}
          aria-label="Отправить"
          className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-[#107f8c] text-white disabled:opacity-50"
        >
          <Send size={19} />
        </button>
      </form>
    </div>
  );
}
