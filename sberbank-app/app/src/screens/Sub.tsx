import { useBank, useSnapshot } from "../lib/bank";
import { useState } from "react";
import { ChevronRight, Copy, Send, ChevronDown, Check } from "lucide-react";
import { PageHeader, PrimaryButton } from "../components/ui-kit";
import { formatMoney } from "../lib/format";
import type { Screen } from "../types";

/* ---------- Реквизиты счёта ---------- */
export function AccountScreen({
  id,
  go,
}: {
  id?: string;
  go: (s: Screen) => void;
}) {
  const { accounts, profile, catalog: { company } } = useSnapshot();
  const acc = accounts.find((a) => a.id === id) ?? accounts[0];
  const [copied, setCopied] = useState(false);
  const rows = [
    ["Наименование клиента", profile?.name ?? company.name],
    ["УНП", profile ? (profile.unp ?? "—") : company.unp],
    ["Номер счёта", acc.number],
    ["Валюта счета", acc.currency],
    ["БИК банка", "AKBBBY2X"],
    ["Наименование банка", "ОАО «БПС-Сбербанк»"],
    ["Статус", "Открыт"],
  ];
  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <PageHeader title="Реквизиты счета" onBack={() => go({ name: "main" })} />
      <div className="flex-1 overflow-y-auto no-scrollbar">
        <div className="bg-white px-4 py-4">
          <div className="text-[12px] text-[#7d838a]">
            {acc.type} счёт · {acc.currency}
          </div>
          <div className="mt-1 font-display text-[24px] font-semibold text-[#181c1d]">
            {formatMoney(acc.balance, acc.currency)}
          </div>
        </div>
        <div className="mt-2 bg-white px-4 py-1">
          {rows.map(([k, v]) => (
            <div
              key={k}
              className="border-b border-[#f2f4f7] py-3 last:border-0"
            >
              <div className="text-[12px] text-[#7d838a]">{k}</div>
              <div className="mt-0.5 flex items-center justify-between gap-2">
                <span className="text-[14px] text-[#181c1d]">{v}</span>
                {k === "Номер счёта" && (
                  <button
                    onClick={() => {
                      navigator.clipboard
                        ?.writeText(acc.number)
                        .catch(() => {});
                      setCopied(true);
                      setTimeout(() => setCopied(false), 1500);
                    }}
                    className="flex cursor-pointer items-center gap-1 text-[13px] font-medium text-[#107f8c] active:opacity-60"
                  >
                    {copied ? <Check size={15} /> : <Copy size={15} />}
                    {copied ? "Скопировано" : "Копировать"}
                  </button>
                )}
              </div>
            </div>
          ))}
        </div>
        <div className="p-4">
          <PrimaryButton onClick={() => go({ name: "statement" })}>
            Заказать выписку
          </PrimaryButton>
        </div>
      </div>
    </div>
  );
}

/* ---------- Выписка ---------- */
export function StatementScreen({ go }: { go: (s: Screen) => void }) {
  const { operations: ops } = useSnapshot();
  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <PageHeader
        title="Выписка по счету"
        onBack={() => go({ name: "main" })}
      />
      <div className="flex-1 overflow-y-auto no-scrollbar">
        <div className="bg-white px-4 py-3 text-[13px] text-[#7d838a]">
          Период: {ops.length ? `${[...ops].sort((a,b)=>a.date.localeCompare(b.date))[0].date} — ${[...ops].sort((a,b)=>b.date.localeCompare(a.date))[0].date}` : "операций пока нет"}
        </div>
        {ops.map((d) => (
          <div
            key={d.id}
            className="flex items-center gap-3 border-b border-[#f2f4f7] bg-white px-4 py-3"
          >
            <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-[#eef6f7] text-[#107f8c]">
              <Send size={17} />
            </span>
            <span className="min-w-0 flex-1">
              <span className="block truncate text-[14px] font-medium text-[#181c1d]">
                {d.counterparty}
              </span>
              <span className="block text-[12px] text-[#7d838a]">
                {d.purpose} · {d.date}
              </span>
            </span>
            <span className="text-[14px] font-semibold text-[#181c1d]">
              {formatMoney(d.amount, d.currency)}
            </span>
          </div>
        ))}
        <div className="p-4">
          <PrimaryButton onClick={() => go({ name: "statement" })}>
            Скачать PDF
          </PrimaryButton>
          <p className="mt-2 text-center text-[12px] text-[#7d838a]">
            Демо: формирование файла недоступно
          </p>
        </div>
      </div>
    </div>
  );
}

/* ---------- Платёжное поручение ---------- */
export function PaymentScreen({ go }: { go: (s: Screen) => void }) {
  const bank = useBank();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const { accounts } = useSnapshot();
  const [amount, setAmount] = useState("");
  const [receiver, setReceiver] = useState("");
  const [purpose, setPurpose] = useState("");
  const [sent, setSent] = useState(false);
  const valid =
    amount !== "" && receiver.trim() !== "" && purpose.trim() !== "";

  if (sent) {
    return (
      <div className="flex h-full flex-col items-center justify-center bg-white px-8 text-center screen-in">
        <span className="flex h-16 w-16 items-center justify-center rounded-full bg-[#e3f4f0]">
          <Check size={32} className="text-[#21a19a]" />
        </span>
        <h2 className="mt-4 font-display text-[18px] font-semibold">
          Документ создан
        </h2>
        <p className="mt-2 text-[13px] leading-5 text-[#7d838a]">
          Платёжное поручение на {formatMoney(parseFloat(amount) || 0, "BYN")}{" "}
          сохранено в черновиках и ожидает подписания
        </p>
        <div className="mt-6 w-full">
          <PrimaryButton onClick={() => go({ name: "agent" })}>
            Проверить и подтвердить
          </PrimaryButton>
        </div>
      </div>
    );
  }

  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <PageHeader
        title="Платёжное поручение"
        onBack={() => go({ name: "create" })}
      />
      <div className="flex-1 overflow-y-auto no-scrollbar p-4">
        <div className="rounded-2xl bg-white p-4">
          <label className="block">
            <span className="text-[12px] font-medium text-[#7d838a]">
              Счёт плательщика
            </span>
            <div className="mt-1 flex items-center justify-between rounded-xl border border-[#d0d7dd] px-4">
              <span className="py-3 text-[15px] text-[#181c1d]">
                BYN · {accounts[0].number.slice(-4)} ·{" "}
                {formatMoney(accounts[0].balance, "BYN")}
              </span>
              <ChevronDown size={18} className="text-[#7d838a]" />
            </div>
          </label>
          <label className="mt-4 block">
            <span className="text-[12px] font-medium text-[#7d838a]">
              Получатель
            </span>
            <input
              value={receiver}
              onChange={(e) => setReceiver(e.target.value)}
              placeholder="УНП или наименование"
              className="mt-1 h-12 w-full rounded-xl border border-[#d0d7dd] px-4 text-[15px] outline-none focus:border-[#107f8c]"
            />
          </label>
          <label className="mt-4 block">
            <span className="text-[12px] font-medium text-[#7d838a]">
              Сумма, Br
            </span>
            <input
              value={amount}
              onChange={(e) => setAmount(e.target.value)}
              inputMode="decimal"
              placeholder="0,00"
              className="mt-1 h-12 w-full rounded-xl border border-[#d0d7dd] px-4 text-[15px] outline-none focus:border-[#107f8c]"
            />
          </label>
          <label className="mt-4 block">
            <span className="text-[12px] font-medium text-[#7d838a]">
              Назначение платежа
            </span>
            <textarea
              value={purpose}
              onChange={(e) => setPurpose(e.target.value)}
              placeholder="Например, оплата по договору №…"
              rows={3}
              className="mt-1 w-full resize-none rounded-xl border border-[#d0d7dd] px-4 py-3 text-[15px] outline-none focus:border-[#107f8c]"
            />
          </label>
        </div>
        <div className="mt-4">
          {error && (
            <p role="alert" className="mb-3 text-[14px] text-[#db1237]">
              {error}
            </p>
          )}
          <PrimaryButton
            disabled={!valid || busy}
            onClick={async () => {
              if (busy) return;
              setBusy(true);
              setError("");
              try {
                const r = await bank.chat(
                  `Подготовь новый платёж получателю ${receiver}. Сумма ${amount} BYN. Назначение: ${purpose}`,
                );
                if (r.draft) setSent(true);
                else setError(r.reply);
              } catch (e) {
                setError(
                  e instanceof Error
                    ? e.message
                    : "Не удалось создать документ.",
                );
              } finally {
                setBusy(false);
              }
            }}
          >
            Создать документ
          </PrimaryButton>
        </div>
        <div className="h-4" />
      </div>
    </div>
  );
}

/* ---------- ЕРИП ---------- */
export function EripScreen({ go }: { go: (s: Screen) => void }) {
  const { catalog: { eripTree } } = useSnapshot();
  const [open, setOpen] = useState<string | null>(null);
  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <PageHeader title="ЕРИП" onBack={() => go({ name: "create" })} />
      <div className="flex-1 overflow-y-auto no-scrollbar">
        <div className="bg-white px-4 py-3 text-[13px] text-[#7d838a]">
          Дерево услуг ЕРИП — выберите категорию платежа
        </div>
        {eripTree.map((c) => (
          <div key={c.id} className="border-b border-[#f2f4f7] bg-white">
            <button
              onClick={() => setOpen(open === c.id ? null : c.id)}
              aria-expanded={open === c.id}
              className="flex w-full cursor-pointer items-center justify-between px-4 py-3.5 text-left active:bg-[#f6fafb]"
            >
              <span className="text-[14px] font-medium text-[#181c1d]">
                {c.title}
              </span>
              <ChevronRight
                size={18}
                className={`text-[#b2b8bf] transition-transform ${open === c.id ? "rotate-90" : ""}`}
              />
            </button>
            {open === c.id &&
              c.children.map((ch) => (
                <button
                  key={ch}
                  onClick={() => go({ name: "payment" })}
                  className="flex w-full cursor-pointer items-center justify-between bg-[#f6fafb] py-3 pl-8 pr-4 text-left active:bg-[#eef6f7]"
                >
                  <span className="text-[14px] text-[#181c1d]">{ch}</span>
                  <ChevronRight size={16} className="text-[#b2b8bf]" />
                </button>
              ))}
          </div>
        ))}
      </div>
    </div>
  );
}

/* ---------- Чат ---------- */
export function ChatScreen({ go }: { go: (s: Screen) => void }) {
  const { catalog: { chatMessages } } = useSnapshot();
  const [msg, setMsg] = useState("");
  const [list, setList] = useState(chatMessages);
  const send = () => {
    if (!msg.trim()) return;
    setList((l) => [
      ...l,
      { id: `m${l.length + 1}`, from: "me", text: msg.trim(), time: "сейчас" },
    ]);
    setMsg("");
  };
  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <PageHeader
        title="Чат с поддержкой"
        onBack={() => go({ name: "main" })}
      />
      <div className="flex-1 overflow-y-auto no-scrollbar p-4">
        {list.map((m) => (
          <div
            key={m.id}
            className={`mb-3 flex ${m.from === "me" ? "justify-end" : "justify-start"}`}
          >
            <div
              className={`max-w-[80%] rounded-2xl px-4 py-2.5 text-[14px] leading-5 ${
                m.from === "me"
                  ? "rounded-br-md bg-[#107f8c] text-white"
                  : "rounded-bl-md bg-white text-[#181c1d]"
              }`}
            >
              {m.text}
              <div
                className={`mt-1 text-right text-[10px] ${m.from === "me" ? "text-white/60" : "text-[#b2b8bf]"}`}
              >
                {m.time}
              </div>
            </div>
          </div>
        ))}
      </div>
      <form
        className="flex shrink-0 items-center gap-2 border-t border-[#e4e8eb] bg-white p-3"
        style={{ paddingBottom: "calc(0.75rem + env(safe-area-inset-bottom))" }}
        onSubmit={(e) => {
          e.preventDefault();
          send();
        }}
      >
        <input
          value={msg}
          onChange={(e) => setMsg(e.target.value)}
          placeholder="Сообщение"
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

/* ---------- Уведомления ---------- */
export function NotificationsScreen({ go }: { go: (s: Screen) => void }) {
  const { catalog: { notifications } } = useSnapshot();
  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <PageHeader title="Уведомления" onBack={() => go({ name: "main" })} />
      <div className="flex-1 overflow-y-auto no-scrollbar">
        {notifications.map((n) => (
          <div
            key={n.id}
            className="flex items-start gap-3 border-b border-[#f2f4f7] bg-white px-4 py-3.5"
          >
            <span
              className={`mt-1.5 h-2 w-2 shrink-0 rounded-full ${n.unread ? "bg-[#db1237]" : "bg-transparent"}`}
            />
            <div className="min-w-0 flex-1">
              <div className="text-[14px] font-medium text-[#181c1d]">
                {n.title}
              </div>
              <div className="mt-0.5 text-[13px] text-[#5d5f5f]">{n.text}</div>
              <div className="mt-1 text-[11px] text-[#b2b8bf]">{n.time}</div>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

/* ---------- Контакты ---------- */
export function ContactsScreen({ go }: { go: (s: Screen) => void }) {
  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <PageHeader title="Контакты" onBack={() => go({ name: "main" })} />
      <div className="flex-1 overflow-y-auto no-scrollbar bg-white">
        {[
          ["Контакт-центр", "+375 (17) 229-59-59"],
          ["Для юридических лиц", "+375 (17) 318-84-44"],
          ["E-mail", "helpdesk@bps-sberbank.by"],
          ["Режим работы", "Пн–Пт 8:30–17:00"],
        ].map(([k, v]) => (
          <div key={k} className="border-b border-[#f2f4f7] px-4 py-3.5">
            <div className="text-[12px] text-[#7d838a]">{k}</div>
            <div className="mt-0.5 text-[15px] font-medium text-[#107f8c]">
              {v}
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

/* ---------- Курсы валют ---------- */
export function RatesScreen({ go }: { go: (s: Screen) => void }) {
  const { catalog: { exchangeRates } } = useSnapshot();
  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <PageHeader title="Курсы валют" onBack={() => go({ name: "more" })} />
      <p className="px-4 py-2 text-[12px] text-[#7d838a]">Учебные курсы из демо-набора</p>
      <div className="flex-1 overflow-y-auto no-scrollbar bg-white">
        <div className="flex px-4 py-2 text-[12px] text-[#7d838a]">
          <span className="flex-1">Валюта</span>
          <span className="w-20 text-right">Покупка</span>
          <span className="w-20 text-right">Продажа</span>
        </div>
        {exchangeRates.map((r) => (
          <div
            key={r.code}
            className="flex items-center border-b border-[#f2f4f7] px-4 py-3.5"
          >
            <span className="flex-1 text-[15px] font-medium text-[#181c1d]">
              {r.code}
            </span>
            <span className="w-20 text-right text-[15px] text-[#181c1d]">
              {r.buy.toFixed(4)}
            </span>
            <span className="w-20 text-right text-[15px] text-[#181c1d]">
              {r.sell.toFixed(4)}
            </span>
          </div>
        ))}
      </div>
    </div>
  );
}

/* ---------- Ограничения ---------- */
export function RestrictionsScreen({ go }: { go: (s: Screen) => void }) {
  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <PageHeader
        title="Ограничения по счету"
        onBack={() => go({ name: "main" })}
      />
      <div className="flex flex-1 flex-col items-center justify-center px-8 text-center">
        <Check size={44} className="text-[#21a19a]" />
        <h2 className="mt-4 font-display text-[17px] font-semibold">
          Ограничений нет
        </h2>
        <p className="mt-2 text-[13px] text-[#7d838a]">
          По счетам вашей организации не наложено арестов и ограничений
        </p>
      </div>
    </div>
  );
}

/* ---------- Профиль ---------- */
export function ProfileScreen({ go }: { go: (s: Screen) => void }) {
  const { profile, catalog: { company } } = useSnapshot();
  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <PageHeader
        title="Профиль организации"
        onBack={() => go({ name: "main" })}
      />
      <div className="flex-1 overflow-y-auto no-scrollbar bg-white">
        {[
          ["Наименование организации", profile?.name ?? company.name],
          ["УНП", profile ? (profile.unp ?? "—") : company.unp],
          ["Пакет услуг", "Бизнес-старт"],
          ["Клиент-менеджер", company.manager],
          ["Статус счёта", "Активен"],
        ].map(([k, v]) => (
          <div key={k} className="border-b border-[#f2f4f7] px-4 py-3.5">
            <div className="text-[12px] text-[#7d838a]">{k}</div>
            <div className="mt-0.5 text-[14px] text-[#181c1d]">{v}</div>
          </div>
        ))}
      </div>
    </div>
  );
}

/* ---------- Настройки ---------- */
export function SettingsScreen({ go }: { go: (s: Screen) => void }) {
  const [push, setPush] = useState(true);
  const [bio, setBio] = useState(false);
  const Row = ({
    title,
    sub,
    value,
    onChange,
  }: {
    title: string;
    sub: string;
    value: boolean;
    onChange: (v: boolean) => void;
  }) => (
    <div className="flex items-center gap-3 border-b border-[#f2f4f7] bg-white px-4 py-3.5">
      <div className="min-w-0 flex-1">
        <div className="text-[14px] font-medium text-[#181c1d]">{title}</div>
        <div className="text-[12px] text-[#7d838a]">{sub}</div>
      </div>
      <button
        role="switch"
        aria-checked={value}
        aria-label={title}
        onClick={() => onChange(!value)}
        className={`relative h-7 w-12 shrink-0 cursor-pointer rounded-full transition-colors ${value ? "bg-[#107f8c]" : "bg-[#d0d7dd]"}`}
      >
        <span
          className={`absolute top-0.5 h-6 w-6 rounded-full bg-white shadow transition-all ${value ? "left-[22px]" : "left-0.5"}`}
        />
      </button>
    </div>
  );
  return (
    <div className="flex h-full flex-col bg-app screen-in">
      <PageHeader title="Настройки" onBack={() => go({ name: "more" })} />
      <div className="flex-1 overflow-y-auto no-scrollbar">
        <Row
          title="Push-уведомления"
          sub="Списания, зачисления, предложения"
          value={push}
          onChange={setPush}
        />
        <Row
          title="Вход по биометрии"
          sub="Отпечаток или Face ID"
          value={bio}
          onChange={setBio}
        />
        <div className="mt-2 bg-white px-4 py-3.5">
          <div className="text-[14px] font-medium text-[#181c1d]">
            О приложении
          </div>
          <div className="mt-0.5 text-[12px] text-[#7d838a]">
            Версия 3.0.36 (132) · веб-прототип
          </div>
        </div>
      </div>
    </div>
  );
}
