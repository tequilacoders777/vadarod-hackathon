import { useState } from "react";
import { Sparkles, Send } from "lucide-react";
import { accounts, documents, operations } from "../data/mock";
import { formatMoney } from "../lib/format";

interface Msg {
  id: number;
  from: "me" | "agent";
  text: string;
}

interface Draft {
  counterparty: string;
  amount: number;
  currency: string;
  purpose: string;
}

const suggestions = [
  "Найди последний платёж поставщику",
  "Повтори последний платёж поставщику",
  "Хватит ли денег до конца месяца?",
];

const fmt = (n: number, c: string) => formatMoney(Math.abs(n), c);

export function AgentScreen() {
  const [list, setList] = useState<Msg[]>([
    {
      id: 1,
      from: "agent",
      text: "Здравствуйте! Я ИИ-агент СберБизнес. Работаю в симуляции на синтетических данных: могу найти платёж, подготовить перевод (только после вашего подтверждения) или оценить, хватит ли денег до конца месяца.",
    },
  ]);
  const [input, setInput] = useState("");
  const [draft, setDraft] = useState<Draft | null>(null);
  const [log, setLog] = useState<string[]>([]);

  const push = (from: Msg["from"], text: string) =>
    setList((l) => [...l, { id: l.length + 1, from, text }]);

  const answer = (raw: string) => {
    const text = raw.trim();
    const t = text.toLowerCase();

    // Подтверждение / отказ по подготовленному платежу
    if (draft) {
      if (/^(да|подтверждаю|отправь|ок|давай)/.test(t)) {
        setLog((l) => [
          ...l,
          `Платёж ${fmt(draft.amount, draft.currency)} → ${draft.counterparty}: подтверждён пользователем`,
        ]);
        push(
          "agent",
          `Платёж ${fmt(draft.amount, draft.currency)} получателю «${draft.counterparty}» отправлен в симуляции. Факт вашего подтверждения зафиксирован в структурированном логе.`
        );
        setDraft(null);
        return;
      }
      if (/^(нет|отмена|не надо|отмени)/.test(t)) {
        push("agent", "Операция отменена. Ничего не отправлено — черновик удалён.");
        setDraft(null);
        return;
      }
      push(
        "agent",
        "Жду явного подтверждения: ответьте «Да», чтобы отправить платёж, или «Нет», чтобы отменить. Без подтверждения операция не будет инициирована."
      );
      return;
    }

    // Повтор платежа: цепочка поиск → реквизиты → черновик → подтверждение
    if (/повтори|повторить|ещё раз|еще раз/.test(t)) {
      const last = operations.find((o) => o.amount < 0);
      if (!last) {
        push("agent", "Не нашёл исходящих платежей за период. Уточните контрагента или измените период.");
        return;
      }
      setDraft({
        counterparty: last.counterparty,
        amount: Math.abs(last.amount),
        currency: last.currency,
        purpose: last.purpose,
      });
      push(
        "agent",
        `Нашёл предыдущую операцию и извлёк реквизиты (источник: API поиска операций).\n\nЧерновик платежа:\nПолучатель: ${last.counterparty}\nСумма: ${fmt(last.amount, last.currency)}\nНазначение: ${last.purpose}\n\nПодтвердите отправку: ответьте «Да» или «Нет».`
      );
      return;
    }

    // Поиск транзакции
    if (/плат(ё|е)ж|перевод|операци|транзакци/.test(t)) {
      const found = operations.find((o) =>
        o.counterparty.toLowerCase().split(/[\s«»]/).some((w) => w.length > 3 && t.includes(w))
      );
      if (found) {
        push(
          "agent",
          `Нашёл операцию (источник: API поиска операций):\n\nДата: ${found.date}\nКонтрагент: ${found.counterparty}\nСумма: ${found.amount > 0 ? "+" : "−"}${fmt(found.amount, found.currency)}\nНазначение: ${found.purpose}`
        );
      } else {
        const names = [...new Set(operations.map((o) => o.counterparty))].slice(0, 4).join(", ");
        push(
          "agent",
          `Уточните контрагента — из запроса его определить нельзя. Например: ${names}. Если операции нет за период, могу расширить поиск.`
        );
      }
      return;
    }

    // Финансовый прогноз
    if (/хватит|прогноз|до конца месяца/.test(t)) {
      const balance = accounts.filter((a) => a.currency === "BYN").reduce((s, a) => s + a.balance, 0);
      const planned = documents
        .filter((d) => (d.status === "На подпись" || d.status === "В обработке") && d.currency === "BYN")
        .reduce((s, d) => s + d.amount, 0);
      const rest = balance - planned;
      push(
        "agent",
        `Оценка по синтетическим данным:\n\nБаланс (счета BYN): ${formatMoney(balance, "BYN")}\nИзвестные предстоящие списания: ${formatMoney(planned, "BYN")}\nОстаток после них: ${formatMoney(rest, "BYN")}\n\n${rest >= 0 ? "На известные списания средств хватит." : "Средств не хватит — стоит пополнить счёт."}\n\nДопущение: других списаний до конца месяца не будет. Факты отделены от допущений; данных о незапланированных платежах у меня нет.`
      );
      return;
    }

    // Объяснимость
    if (/почему|как ты|объясни/.test(t)) {
      push(
        "agent",
        `Объясняю логику: я распознаю намерение, выстраиваю шаги и вызываю банковские API в симуляции — результат одного шага использую в следующем. Финансовые действия выполняю только после вашего явного «Да».${log.length ? `\n\nЛог подтверждений:\n${log.map((e) => `• ${e}`).join("\n")}` : "\n\nЛог подтверждений пока пуст."}`
      );
      return;
    }

    // Неоднозначный запрос
    push(
      "agent",
      "Не совсем понял запрос. Могу, например: найти последний платёж поставщику, повторить платёж (с вашим подтверждением) или оценить, хватит ли денег до конца месяца. Уточните, пожалуйста."
    );
  };

  const send = (text: string) => {
    if (!text.trim()) return;
    push("me", text.trim());
    setInput("");
    setTimeout(() => answer(text), 350);
  };

  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <header className="flex shrink-0 items-center gap-3 border-b border-[#e4e8eb] bg-white px-4 py-3">
        <span className="flex h-10 w-10 items-center justify-center rounded-full bg-gradient-to-br from-[#67d4de] to-[#107f8c] text-white">
          <Sparkles size={20} strokeWidth={1.8} />
        </span>
        <div>
          <h1 className="font-display text-[17px] font-semibold text-[#181c1d]">ИИ-агент</h1>
          <p className="text-[11px] text-[#7d838a]">Симуляция · синтетические данные</p>
        </div>
      </header>

      <div className="flex-1 overflow-y-auto no-scrollbar p-4">
        {list.map((m) => (
          <div key={m.id} className={`mb-3 flex ${m.from === "me" ? "justify-end" : "justify-start"}`}>
            <div
              className={`max-w-[85%] whitespace-pre-line rounded-2xl px-4 py-2.5 text-[14px] leading-5 ${
                m.from === "me"
                  ? "rounded-br-md bg-[#107f8c] text-white"
                  : "rounded-bl-md bg-white text-[#181c1d]"
              }`}
            >
              {m.text}
            </div>
          </div>
        ))}
        {list.length <= 1 && (
          <div className="mt-2 flex flex-wrap gap-2">
            {suggestions.map((s) => (
              <button
                key={s}
                onClick={() => send(s)}
                className="cursor-pointer rounded-full border border-[#d0e6e9] bg-white px-3.5 py-1.5 text-[13px] text-[#107f8c] active:bg-[#eef6f7]"
              >
                {s}
              </button>
            ))}
          </div>
        )}
      </div>

      <form
        className="flex shrink-0 items-center gap-2 border-t border-[#e4e8eb] bg-white p-3"
        style={{ paddingBottom: "calc(0.75rem + env(safe-area-inset-bottom))" }}
        onSubmit={(e) => {
          e.preventDefault();
          send(input);
        }}
      >
        <input
          value={input}
          onChange={(e) => setInput(e.target.value)}
          placeholder="Запрос агенту…"
          className="h-11 w-full rounded-full bg-[#f2f4f7] px-4 text-[15px] outline-none"
        />
        <button
          type="submit"
          aria-label="Отправить"
          className="flex h-11 w-11 shrink-0 cursor-pointer items-center justify-center rounded-full bg-[#107f8c] text-white transition-transform active:scale-95"
        >
          <Send size={19} />
        </button>
      </form>
    </div>
  );
}
