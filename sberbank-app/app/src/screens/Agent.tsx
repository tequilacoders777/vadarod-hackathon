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

const STORAGE_KEY = "finpilot-chat-history";
const MAX_HISTORY_SIZE = 100; // Максимум сообщений в истории

const greeting: Msg = {
  id: 0,
  from: "agent",
  text: "Здравствуйте! Я FinPilot. Могу найти операцию, подготовить платёж и проверить будущий остаток. Любой платёж требует подтверждения.",
};

const suggestions = [
  "Найди последний платёж ООО «Альфа»",
  "Повтори последний платёж за аренду и проверь, хватит ли денег до конца месяца",
  "Какой баланс?",
];

// Проверка на бессмысленный текст (набор случайных букв)
function isGibberish(text: string): boolean {
  const cleanText = text.toLowerCase().trim();
  
  // Если текст слишком короткий (менее 2 букв) - считаем бессмысленным
  if (cleanText.length < 2) return true;
  
  // Проверяем наличие гласных букв (русских и английских)
  const vowels = /[аеёиоуыэюяaeiouy]/i;
  const hasVowels = vowels.test(cleanText);
  
  // Если нет гласных - это набор согласных (бессмыслица)
  if (!hasVowels) return true;
  
  // Проверяем соотношение согласных к общему количеству букв
  const letters = cleanText.replace(/[^a-zа-яё]/gi, "");
  const consonants = letters.replace(/[аеёиоуыэюяaeiouy]/gi, "");
  
  if (letters.length > 0) {
    const consonantRatio = consonants.length / letters.length;
    // Если более 80% согласных - вероятно бессмыслица
    if (consonantRatio > 0.8) return true;
  }
  
  // Проверяем, есть ли осмысленные слова (минимум 2 буквы подряд)
  const words = cleanText.split(/\s+/);
  const meaningfulWords = words.filter(w => w.length >= 2 && /[аеёиоуыэюяaeiouy]/i.test(w));
  
  // Если нет осмысленных слов - бессмыслица
  if (meaningfulWords.length === 0) return true;
  
  return false;
}

// Очистка ответа от технических секций
function cleanResponse(text: string): string {
  let cleaned = text;
  
  // Убираем секции "Источники и расчет", "Sources", "Calculation"
  const sectionsToRemove = [
    /[\s\S]*?(?:источники? и расчет|sources? and calculation|расчет|источники?)[:\s][\s\S]*/i,
    /[\s\S]*?(?:technical details|execution trace|system info)[:\s][\s\S]*/i,
  ];
  
  for (const pattern of sectionsToRemove) {
    const match = cleaned.match(pattern);
    if (match) {
      cleaned = cleaned.replace(match[0], "");
    }
  }
  
  return cleaned.trim();
}

function loadChatHistory(): Msg[] {
  try {
    const saved = localStorage.getItem(STORAGE_KEY);
    if (saved) {
      const parsed = JSON.parse(saved);
      if (Array.isArray(parsed) && parsed.length > 0) {
        // Ограничиваем размер истории
        return parsed.slice(-MAX_HISTORY_SIZE);
      }
    }
  } catch (e) {
    console.error("Failed to load chat history:", e);
  }
  return [greeting];
}

function saveChatHistory(list: Msg[]) {
  try {
    // Сохраняем только последние MAX_HISTORY_SIZE сообщений
    const toSave = list.slice(-MAX_HISTORY_SIZE);
    localStorage.setItem(STORAGE_KEY, JSON.stringify(toSave));
  } catch (e) {
    console.error("Failed to save chat history:", e);
  }
}

export function AgentScreen() {
  const bank = useBank(),
    [list, setList] = useState<Msg[]>(() => loadChatHistory());
  
  // Сохраняем в localStorage при каждом изменении
  useEffect(() => {
    saveChatHistory(list);
  }, [list]);
  
  const [input, setInput] = useState(""),
    [busy, setBusy] = useState(false),
    [error, setError] = useState(""),
    [events, setEvents] = useState<unknown[] | null>(null),
    [showClearConfirm, setShowClearConfirm] = useState(false);
  
  const end = useRef<HTMLDivElement>(null),
    lock = useRef(false);
  
  useEffect(() => {
    end.current?.scrollIntoView({ behavior: "smooth" });
  }, [list, busy]);
  
  const push = (from: Msg["from"], text: string, result?: BankReply) =>
    setList((l) => [...l, { id: Date.now() + l.length, from, text, result }]);
  
  const send = async (text: string) => {
    if (!text.trim() || lock.current) return;
    
    // Проверка на бессмысленный ввод
    if (isGibberish(text)) {
      push("me", text.trim());
      push("agent", "Уточните, пожалуйста, назначение платежа. Я могу помочь с поиском операций, подготовкой платежей и проверкой баланса.");
      setInput("");
      return;
    }
    
    lock.current = true;
    setBusy(true);
    setError("");
    push("me", text.trim());
    setInput("");
    
    try {
      const r = await bank.chat(text.trim());
      // Очищаем ответ от технических секций
      const cleanedReply = cleanResponse(r.reply);
      push("agent", cleanedReply, r);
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
      const cleanedReply = cleanResponse(r.reply);
      push("agent", cleanedReply, r);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Не удалось получить статус.");
    } finally {
      setBusy(false);
      lock.current = false;
    }
  };
  
  const clearChat = () => {
    setList([greeting]);
    localStorage.removeItem(STORAGE_KEY);
    setShowClearConfirm(false);
  };

  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <header className="flex shrink-0 items-center gap-3 border-b border-[#e4e8eb] bg-white px-4 py-3">
        <span className="flex h-10 w-10 items-center justify-center rounded-full bg-gradient-to-br from-[#67d4de] to-[#107f8c] text-white">
          <Sparkles size={20} />
        </span>
        <div className="flex-1">
          <h1 className="font-display text-[17px] font-semibold">
            FinPilot
          </h1>
          <p className="text-[13px] text-[#7d838a]">
            ИИ-ассистент для бизнеса
          </p>
        </div>
        <button
          onClick={() => setShowClearConfirm(true)}
          className="text-[12px] text-[#7d838a] hover:text-[#107f8c] transition-colors"
          title="Очистить чат"
        >
          Очистить
        </button>
      </header>
      
      {/* Модальное окно подтверждения очистки */}
      {showClearConfirm && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
          <div className="w-full max-w-sm rounded-2xl bg-white p-6 shadow-xl">
            <h3 className="text-[16px] font-semibold text-[#181c1d]">Очистить историю?</h3>
            <p className="mt-2 text-[14px] text-[#7d838a]">
              Все сообщения будут удалены. Это действие нельзя отменить.
            </p>
            <div className="mt-4 flex gap-3">
              <button
                onClick={() => setShowClearConfirm(false)}
                className="flex-1 rounded-xl border border-[#d0d7dd] py-2.5 text-[14px] font-medium text-[#181c1d] transition-colors hover:bg-[#f2f4f7]"
              >
                Отмена
              </button>
              <button
                onClick={clearChat}
                className="flex-1 rounded-xl bg-[#db1237] py-2.5 text-[14px] font-medium text-white transition-colors hover:bg-[#b8102f]"
              >
                Очистить
              </button>
            </div>
          </div>
        </div>
      )}
      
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
                  <dt className="text-[#7d838a]">Баланс</dt>
                  <dd className="text-right font-medium">{formatMoney(m.result.forecast.balance, "BYN")}</dd>
                  <dt className="text-[#7d838a]">Известные расходы</dt>
                  <dd className="text-right font-medium">{formatMoney(m.result.forecast.planned_out, "BYN")}</dd>
                  <dt className="text-[#7d838a]">Новый платёж</dt>
                  <dd className="text-right font-medium">{formatMoney(m.result.forecast.new_payment, "BYN")}</dd>
                  <dt className="text-[#7d838a]">Прогноз остатка</dt>
                  <dd className="text-right font-semibold">{formatMoney(m.result.forecast.end, "BYN")}</dd>
                  {m.result.forecast.assumptions.length > 0 && (
                    <p className="col-span-2 mt-2 text-[13px] text-[#7d838a]">
                      {m.result.forecast.assumptions.join(" ")}
                    </p>
                  )}
                </dl>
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
                className="rounded-2xl border border-[#d0e6e9] bg-white px-3 py-2 text-left text-[14px] text-[#107f8c] disabled:opacity-50 transition-colors hover:bg-[#f6fafb]"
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
              <dt className="text-[#7d838a]">Получатель</dt>
              <dd>{bank.pending.recipient}</dd>
              <dt className="text-[#7d838a]">Счёт получателя</dt>
              <dd>{bank.pending.account}</dd>
              <dt className="text-[#7d838a]">Банк</dt>
              <dd>{bank.pending.bank}</dd>
              <dt className="text-[#7d838a]">Счёт списания</dt>
              <dd>
                {bank.snapshot?.accounts.find((a) => a.favorite)?.name ??
                  bank.snapshot?.accounts[0]?.name ??
                  "—"}
              </dd>
              <dt className="text-[#7d838a]">Сумма</dt>
              <dd className="text-[20px] font-semibold">
                {formatMoney(bank.pending.amount, bank.pending.currency)}
              </dd>
              <dt className="text-[#7d838a]">Назначение</dt>
              <dd>{bank.pending.purpose}</dd>
              <dt className="text-[#7d838a]">Действует до</dt>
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
                className="rounded-xl bg-[#107f8c] p-3 text-[14px] text-white disabled:opacity-50 transition-colors hover:bg-[#0d6670]"
              >
                Подтвердить
              </button>
              <button
                disabled={busy}
                onClick={() => decide("cancel")}
                className="rounded-xl border p-3 text-[14px] transition-colors hover:bg-[#f6fafb]"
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
          className="h-11 w-full rounded-full bg-[#f2f4f7] px-4 text-[16px] outline-none focus:bg-[#e8f4f5] transition-colors"
        />
        <button
          type="submit"
          disabled={busy || !input.trim()}
          aria-label="Отправить"
          className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-[#107f8c] text-white disabled:opacity-50 transition-transform active:scale-95"
        >
          <Send size={19} />
        </button>
      </form>
    </div>
  );
}
