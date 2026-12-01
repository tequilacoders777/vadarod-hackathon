import { useState } from "react";
import {
  Bell,
  ChevronDown,
  Eye,
  EyeOff,
  MessageCircle,
  FileText,
  CreditCard,
  Share2,
  AlertCircle,
  MoreHorizontal,
  Mail,
  Phone,
  ChevronRight,
} from "lucide-react";
import { accounts, banners, company, currencySymbol } from "../data/mock";
import { formatMoney, maskAccount } from "../lib/format";
import type { Screen } from "../types";

export function MainScreen({ go }: { go: (s: Screen) => void }) {
  const [showBalance, setShowBalance] = useState(true);
  const [activeAccount, setActiveAccount] = useState(0);
  const [banner, setBanner] = useState(0);

  const total = accounts
    .filter((a) => a.currency === "BYN")
    .reduce((s, a) => s + a.balance, 0);

  return (
    <div className="flex h-full flex-col overflow-hidden bg-app">
      {/* Шапка: клиент + действия */}
      <header className="shrink-0 bg-white px-4 pb-2 pt-3">
        <div className="flex items-center gap-2">
          <button
            onClick={() => go({ name: "profile" })}
            className="flex min-w-0 flex-1 cursor-pointer items-center gap-1 rounded-lg py-1 text-left active:bg-[#f2f4f7]"
          >
            <span className="truncate font-display text-[17px] font-semibold text-[#181c1d]">
              {company.name}
            </span>
            <ChevronDown size={18} className="shrink-0 text-[#7d838a]" />
          </button>
          <button
            onClick={() => go({ name: "chat" })}
            aria-label="Чат с поддержкой"
            className="flex h-11 w-11 cursor-pointer items-center justify-center rounded-full text-[#107f8c] active:bg-[#f2f4f7]"
          >
            <MessageCircle size={24} strokeWidth={1.8} />
          </button>
          <button
            onClick={() => go({ name: "notifications" })}
            aria-label="Уведомления"
            className="relative flex h-11 w-11 cursor-pointer items-center justify-center rounded-full text-[#107f8c] active:bg-[#f2f4f7]"
          >
            <Bell size={24} strokeWidth={1.8} />
            <span className="absolute right-2.5 top-2.5 h-2 w-2 rounded-full bg-[#db1237]" />
          </button>
        </div>
      </header>

      <div className="flex-1 overflow-y-auto no-scrollbar">
        {/* Общий баланс */}
        <section className="bg-white px-4 pb-4 pt-2">
          <div className="flex items-center gap-2">
            <span className="text-[13px] text-[#7d838a]">Всего доступно на счетах:</span>
            <button
              onClick={() => setShowBalance((v) => !v)}
              aria-label={showBalance ? "Скрыть баланс" : "Показать баланс"}
              className="cursor-pointer text-[#7d838a] active:opacity-60"
            >
              {showBalance ? <Eye size={16} /> : <EyeOff size={16} />}
            </button>
          </div>
          <div className="mt-1 font-display text-[28px] font-semibold leading-8 text-[#181c1d]">
            {showBalance ? formatMoney(total, "BYN") : "••• ••• Br"}
          </div>
        </section>

        {/* Карточки счетов */}
        <section className="mt-2 bg-white py-3">
          <div
            className="flex gap-3 overflow-x-auto px-4 no-scrollbar"
            onScroll={(e) => {
              const el = e.currentTarget;
              const i = Math.round(el.scrollLeft / (el.scrollWidth / accounts.length));
              setActiveAccount(Math.min(i, accounts.length - 1));
            }}
          >
            {accounts.map((a) => (
              <article
                key={a.id}
                className="w-[300px] shrink-0 cursor-pointer rounded-2xl bg-gradient-to-br from-[#107f8c] to-[#0a5f69] p-4 text-white transition-transform active:scale-[0.98]"
                onClick={() => go({ name: "account", id: a.id })}
              >
                <div className="flex items-start justify-between">
                  <div>
                    <div className="text-[13px] text-white/80">{a.name}</div>
                    <div className="mt-0.5 text-[12px] text-white/60">
                      {a.currency} · {maskAccount(a.number)}
                    </div>
                  </div>
                  {a.favorite && (
                    <span className="rounded-md bg-white/20 px-1.5 py-0.5 text-[10px] font-medium">
                      Любимый
                    </span>
                  )}
                </div>
                <div className="mt-6 font-display text-[22px] font-semibold">
                  {showBalance
                    ? `${new Intl.NumberFormat("ru-RU", { minimumFractionDigits: 2 }).format(a.balance)} ${currencySymbol[a.currency]}`
                    : "•••"}
                </div>
              </article>
            ))}
          </div>
          <div className="mt-2 flex justify-center gap-1.5">
            {accounts.map((a, i) => (
              <span
                key={a.id}
                className={`h-1.5 rounded-full transition-all ${i === activeAccount ? "w-4 bg-[#107f8c]" : "w-1.5 bg-[#d0d7dd]"}`}
              />
            ))}
          </div>

          {/* Действия по счёту */}
          <div className="mt-3 flex justify-between px-4">
            {[
              { icon: FileText, label: "Выписка", to: { name: "statement" } as Screen },
              { icon: CreditCard, label: "Карты", to: { name: "products" } as Screen },
              { icon: Share2, label: "Реквизиты", to: { name: "account", id: accounts[activeAccount].id } as Screen },
              { icon: AlertCircle, label: "Огранич-я", to: { name: "restrictions" } as Screen },
              { icon: MoreHorizontal, label: "Еще", to: { name: "account", id: accounts[activeAccount].id } as Screen },
            ].map((a) => (
              <button
                key={a.label}
                onClick={() => go(a.to)}
                className="flex w-16 cursor-pointer flex-col items-center gap-1.5 rounded-xl py-1 active:bg-[#f2f4f7]"
              >
                <span className="flex h-11 w-11 items-center justify-center rounded-full bg-[#eef6f7] text-[#107f8c]">
                  <a.icon size={20} strokeWidth={1.8} />
                </span>
                <span className="text-[11px] leading-3 text-[#5d5f5f]">{a.label}</span>
              </button>
            ))}
          </div>
        </section>

        {/* Баннеры */}
        <section className="mt-2 bg-white py-3">
          <div
            className="flex gap-3 overflow-x-auto px-4 no-scrollbar"
            onScroll={(e) => {
              const el = e.currentTarget;
              setBanner(Math.min(Math.round(el.scrollLeft / 260), banners.length - 1));
            }}
          >
            {banners.map((b) => (
              <button
                key={b.id}
                onClick={() => go({ name: "products" })}
                className="w-[240px] shrink-0 cursor-pointer rounded-2xl bg-[#eef6f7] p-4 text-left transition-transform active:scale-[0.98]"
              >
                <div className="font-display text-[15px] font-semibold text-[#181c1d]">{b.title}</div>
                <div className="mt-1 text-[12px] leading-4 text-[#5d5f5f]">{b.text}</div>
                <div className="mt-3 inline-flex items-center gap-1 text-[13px] font-semibold text-[#107f8c]">
                  {b.cta} <ChevronRight size={14} />
                </div>
              </button>
            ))}
          </div>
          <div className="mt-2 flex justify-center gap-1.5">
            {banners.map((b, i) => (
              <span
                key={b.id}
                className={`h-1.5 rounded-full transition-all ${i === banner ? "w-4 bg-[#107f8c]" : "w-1.5 bg-[#d0d7dd]"}`}
              />
            ))}
          </div>
        </section>

        {/* Связь с банком */}
        <section className="mt-2 bg-white px-4 py-3">
          <h2 className="font-display text-[15px] font-semibold text-[#181c1d]">Связь с банком</h2>
          {[
            { icon: MessageCircle, title: "Чат с поддержкой", sub: "Решим банковские вопросы до 18:00", to: { name: "chat" } as Screen },
            { icon: Mail, title: "Письма", sub: "Сообщения от банка, справки, приложения", to: { name: "chat" } as Screen },
            { icon: Bell, title: "Уведомления", sub: "Списания, зачисления, персональные предложения", to: { name: "notifications" } as Screen },
            { icon: Phone, title: "Контакты", sub: "Номера телефонов, ссылки и режим работы", to: { name: "contacts" } as Screen },
          ].map((r) => (
            <button
              key={r.title}
              onClick={() => go(r.to)}
              className="flex w-full cursor-pointer items-center gap-3 border-b border-[#f2f4f7] py-3 text-left last:border-0 active:bg-[#f6fafb]"
            >
              <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-[#eef6f7] text-[#107f8c]">
                <r.icon size={19} strokeWidth={1.8} />
              </span>
              <span className="min-w-0 flex-1">
                <span className="block text-[14px] font-medium text-[#181c1d]">{r.title}</span>
                <span className="block truncate text-[12px] text-[#7d838a]">{r.sub}</span>
              </span>
              <ChevronRight size={18} className="shrink-0 text-[#b2b8bf]" />
            </button>
          ))}
        </section>

        <div className="h-4" />
      </div>
    </div>
  );
}
