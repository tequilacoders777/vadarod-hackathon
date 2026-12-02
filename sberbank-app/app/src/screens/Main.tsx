import { useSnapshot } from "../lib/bank";
import { useRef, useState } from "react";
import {
  Settings,
  Info,
  ChevronDown,
  Copy,
  Check,
  Share2,
  FileText,
  PenLine,
  Mail,
  MessageCircle,
  ArrowLeftRight,
  ArrowUpRight,
  SlidersHorizontal,
} from "lucide-react";
import type { Screen } from "../types";

type OpFilter = "Все" | "Поступления" | "Списания";

export function MainScreen({ go }: { go: (s: Screen) => void }) {
  const { accounts, operations, documents, profile, catalog } = useSnapshot();
  const { banners, company } = catalog;
  const clientName = profile?.name ?? company.name;
  const [activeAccount, setActiveAccount] = useState(0);
  const [copied, setCopied] = useState(false);
  const [opFilter, setOpFilter] = useState<OpFilter>("Все");
  const swiperRef = useRef<HTMLDivElement>(null);

  const acc = accounts[activeAccount];

  const copyNumber = () => {
    navigator.clipboard?.writeText(acc.number).catch(() => {});
    setCopied(true);
    setTimeout(() => setCopied(false), 1500);
  };

  const scrollToAccount = (i: number) => {
    const el = swiperRef.current;
    if (el) el.scrollTo({ left: i * el.clientWidth, behavior: "smooth" });
    setActiveAccount(i);
  };

  const ops = operations.filter((o) =>
    opFilter === "Все"
      ? true
      : opFilter === "Поступления"
        ? o.amount > 0
        : o.amount < 0,
  );
  const opDates = [...new Set(ops.map((o) => o.date))];

  return (
    <div className="relative flex h-full flex-col overflow-hidden bg-app">
      {/* Переливающийся фон шапки и блока счёта */}
      <div
        className="bg-aurora pointer-events-none absolute inset-x-0 top-0 h-[430px]"
        style={{
          maskImage: "linear-gradient(180deg, black 55%, transparent 100%)",
          WebkitMaskImage:
            "linear-gradient(180deg, black 55%, transparent 100%)",
        }}
      />

      <div className="relative min-h-0 flex-1 overflow-y-auto no-scrollbar">
        {/* Шапка: клиент + действия */}
        <header className="flex items-center gap-2 px-4 pb-1 pt-3">
          <button
            onClick={() => go({ name: "profile" })}
            className="flex min-w-0 flex-1 cursor-pointer items-center gap-2 rounded-xl py-1 text-left active:opacity-70"
          >
            <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-white/70 font-display text-[16px] font-semibold text-[#0e7a6f] shadow-sm backdrop-blur">
              {clientName.trim().charAt(0).toUpperCase()}
            </span>
            <span className="truncate font-display text-[15px] font-semibold uppercase tracking-wide text-[#181c1d]">
              {clientName}
            </span>
            <ChevronDown size={16} className="shrink-0 text-[#5d5f5f]" />
          </button>
          <button
            onClick={() => go({ name: "settings" })}
            aria-label="Настройки"
            className="flex h-11 w-11 shrink-0 cursor-pointer items-center justify-center rounded-full bg-white/70 text-[#181c1d] shadow-sm backdrop-blur active:opacity-70"
          >
            <Settings size={20} strokeWidth={1.8} />
          </button>
          <button
            onClick={() => go({ name: "more" })}
            aria-label="Информация"
            className="flex h-11 w-11 shrink-0 cursor-pointer items-center justify-center rounded-full bg-white/70 text-[#181c1d] shadow-sm backdrop-blur active:opacity-70"
          >
            <Info size={20} strokeWidth={1.8} />
          </button>
        </header>

        {/* Счёт на переливающемся фоне, свайп вправо/влево переключает счёт */}
        <div
          ref={swiperRef}
          className="flex snap-x snap-mandatory overflow-x-auto no-scrollbar"
          onScroll={(e) => {
            const el = e.currentTarget;
            const i = Math.round(el.scrollLeft / el.clientWidth);
            setActiveAccount(Math.min(i, accounts.length - 1));
          }}
        >
          {accounts.map((a) => (
            <div
              key={a.id}
              className="w-full shrink-0 snap-center px-4 pt-5 text-center"
            >
              <div className="text-[15px] font-medium text-[#181c1d]">
                {a.type} счёт · {a.currency}
              </div>
              <div className="mt-0.5 text-[14px] text-[#3f4448]">
                {clientName}
              </div>
              <button
                onClick={copyNumber}
                className="mx-auto mt-1.5 flex cursor-pointer items-center gap-1.5 text-[13px] tracking-wide text-[#5d5f5f] active:opacity-60"
              >
                {a.number}
                {copied ? (
                  <Check size={14} className="text-[#0e7a6f]" />
                ) : (
                  <Copy size={14} />
                )}
              </button>
              <div className="mt-3 font-display text-[38px] font-semibold leading-10 text-[#181c1d]">
                {new Intl.NumberFormat("ru-RU", {
                  minimumFractionDigits: 2,
                }).format(a.balance)}{" "}
                <span className="text-[20px] font-medium text-[#7d838a]">
                  {a.currency}
                </span>
              </div>
            </div>
          ))}
        </div>

        {/* Действия по счёту */}
        <div className="mt-4 flex justify-center gap-3 px-4">
          <button
            onClick={() => go({ name: "account", id: acc.id })}
            className="flex w-32 cursor-pointer flex-col items-center gap-1.5 rounded-2xl bg-white/60 py-3 shadow-sm backdrop-blur-md transition-transform active:scale-[0.97]"
          >
            <Share2 size={22} strokeWidth={1.8} className="text-[#181c1d]" />
            <span className="text-[13px] font-medium text-[#181c1d]">
              Реквизиты
            </span>
          </button>
          <button
            onClick={() => go({ name: "statement" })}
            className="flex w-32 cursor-pointer flex-col items-center gap-1.5 rounded-2xl bg-white/60 py-3 shadow-sm backdrop-blur-md transition-transform active:scale-[0.97]"
          >
            <FileText size={22} strokeWidth={1.8} className="text-[#181c1d]" />
            <span className="text-[13px] font-medium text-[#181c1d]">
              Выписка
            </span>
          </button>
        </div>

        {/* Индикаторы счетов */}
        <div className="mt-3 flex justify-center">
          <div className="flex items-center gap-1.5 rounded-full bg-white/60 px-3 py-2 shadow-sm backdrop-blur-md">
            {accounts.map((a, i) => (
              <button
                key={a.id}
                onClick={() => scrollToAccount(i)}
                aria-label={`Счёт ${i + 1}`}
                className={`h-1.5 cursor-pointer rounded-full transition-all ${
                  i === activeAccount
                    ? "w-5 bg-[#181c1d]"
                    : "w-1.5 bg-[#9aa2a9]"
                }`}
              />
            ))}
          </div>
        </div>

        {/* Единая стеклянная поверхность: действия, витрина и операции */}
        <div className="relative mx-3 mb-4 mt-4 overflow-hidden rounded-[32px] border border-white/70 bg-white/55 p-3 shadow-[0_18px_50px_rgba(13,74,80,0.1)] backdrop-blur-xl">
          <div className="soft-float pointer-events-none absolute -right-16 -top-24 h-52 w-52 rounded-full bg-[radial-gradient(circle,rgba(122,212,226,0.38),transparent_68%)] blur-xl" />
          <div className="pointer-events-none absolute -left-24 bottom-4 h-56 w-56 rounded-full bg-[radial-gradient(circle,rgba(196,181,253,0.3),transparent_70%)] blur-xl" />

          {/* На подпись / Переписка */}
          <div className="relative flex gap-2.5">
            <button
              onClick={() => go({ name: "docs" })}
              className="group relative flex flex-1 cursor-pointer flex-col gap-2.5 overflow-hidden rounded-[22px] border border-white/80 bg-[linear-gradient(145deg,#ffffff_0%,#e9f9f5_58%,#d9f3ee_100%)] p-3.5 text-left shadow-[0_6px_18px_rgba(16,80,80,0.08)] transition-transform active:scale-[0.98]"
            >
              <span className="pointer-events-none absolute -right-4 -top-6 h-16 w-16 rounded-full bg-[#7ad4e2]/35 blur-md" />
              <span className="relative flex items-center justify-between">
                <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-[linear-gradient(140deg,#67d4de,#107f8c)] text-white shadow-sm">
                  <PenLine size={17} strokeWidth={1.9} />
                </span>
                <ArrowUpRight size={15} className="text-[#0e7a6f]/50" />
              </span>
              <span className="relative">
                <span className="block text-[13.5px] font-semibold text-[#123a3d]">
                  На подпись
                </span>
                <span className="block text-[11.5px] text-[#5f8b8d]">
                  Новых: {documents.filter(d => d.status === "На подпись").length}
                </span>
              </span>
            </button>

            <button
              onClick={() => go({ name: "chat" })}
              className="group relative flex flex-1 cursor-pointer flex-col gap-2.5 overflow-hidden rounded-[22px] border border-white/80 bg-[linear-gradient(145deg,#ffffff_0%,#eef2ff_55%,#e6e9ff_100%)] p-3.5 text-left shadow-[0_6px_18px_rgba(60,60,140,0.08)] transition-transform active:scale-[0.98]"
            >
              <span className="pointer-events-none absolute -right-4 -top-6 h-16 w-16 rounded-full bg-[#b7a6ff]/35 blur-md" />
              <span className="relative flex items-center justify-between">
                <span className="flex h-9 w-9 items-center justify-center rounded-xl bg-[linear-gradient(140deg,#8cc3f8,#4f6fd8)] text-white shadow-sm">
                  <Mail size={17} strokeWidth={1.9} />
                </span>
                <ArrowUpRight size={15} className="text-[#4f6fd8]/50" />
              </span>
              <span className="relative">
                <span className="block text-[13.5px] font-semibold text-[#1d2c55]">
                  Переписка
                </span>
                <span className="block text-[11.5px] text-[#6f7fa8]">
                  Учебная поддержка
                </span>
              </span>
            </button>
          </div>

          {/* Витрина */}
          <div className="relative mt-4 flex items-center justify-between px-1">
            <span className="text-[10.5px] font-semibold uppercase tracking-[0.16em] text-[#6f8b8d]">
              Витрина банка
            </span>
            <button
              onClick={() => go({ name: "products" })}
              className="flex cursor-pointer items-center gap-0.5 text-[11.5px] font-semibold text-[#107f8c] active:opacity-60"
            >
              Все продукты
              <ArrowUpRight size={13} />
            </button>
          </div>
          <div className="relative mt-2 flex gap-3 overflow-x-auto px-1 pb-1 no-scrollbar">
            {banners.map((b) => (
              <button
                key={b.id}
                onClick={() => go({ name: "products" })}
                className={`tile-sheen relative h-[132px] w-[150px] shrink-0 cursor-pointer overflow-hidden rounded-[26px] bg-gradient-to-br p-3.5 text-left shadow-[0_10px_26px_rgba(24,28,29,0.16)] ring-1 ring-white/30 transition-transform active:scale-[0.97] ${b.cls}`}
              >
                <span className="relative z-10 block max-w-[98px] text-[12.5px] font-semibold leading-4">
                  {b.title}
                </span>
                <span className="relative z-10 mt-1.5 flex h-6 w-6 items-center justify-center rounded-full bg-white/25 backdrop-blur-sm">
                  <ArrowUpRight size={13} strokeWidth={2.2} />
                </span>
                <span className="pointer-events-none absolute -bottom-2 -right-1 text-[56px] leading-none drop-shadow-[0_8px_16px_rgba(0,0,0,0.2)]">
                  {b.emoji}
                </span>
              </button>
            ))}
          </div>

          <div className="relative my-4 h-px bg-gradient-to-r from-transparent via-[#0e7a6f]/15 to-transparent" />

          {/* Операции по счетам */}
          <section className="relative px-1">
            <div className="flex items-center gap-2">
              <span className="flex h-9 w-9 items-center justify-center rounded-full bg-[linear-gradient(140deg,#e6f8f6,#cdeeea)] text-[#107f8c]">
                <ArrowLeftRight size={17} strokeWidth={1.8} />
              </span>
              <h2 className="flex-1 font-display text-[14.5px] font-semibold uppercase tracking-wide text-[#181c1d]">
                Операции по счетам
              </h2>
              <button
                aria-label="Фильтр операций"
                className="flex h-9 w-9 cursor-pointer items-center justify-center rounded-full text-[#107f8c] active:bg-white/70"
              >
                <SlidersHorizontal size={18} strokeWidth={1.8} />
              </button>
            </div>
            <button
              onClick={() => go({ name: "statement" })}
              className="mt-1 cursor-pointer text-[12.5px] text-[#7d838a] active:opacity-60"
            >
              За всё время
            </button>
            <div className="mt-2 flex rounded-full bg-white/60 p-1 ring-1 ring-white/70">
              {(["Все", "Поступления", "Списания"] as OpFilter[]).map((f) => (
                <button
                  key={f}
                  onClick={() => setOpFilter(f)}
                  className={`flex-1 cursor-pointer rounded-full py-1.5 text-[12.5px] font-medium transition-colors ${
                    opFilter === f
                      ? "bg-white text-[#181c1d] shadow-sm"
                      : "text-[#7d838a] active:opacity-70"
                  }`}
                >
                  {f}
                </button>
              ))}
            </div>
            <div className="mt-2">
              {opDates.map((date) => (
                <div key={date}>
                  <div className="pb-1 pt-3 text-[11.5px] font-medium text-[#7d838a]">
                    {date}
                  </div>
                  {ops
                    .filter((o) => o.date === date)
                    .map((o) => (
                      <div
                        key={o.id}
                        className="flex items-center justify-between gap-3 border-b border-[#0e7a6f]/10 py-2.5 last:border-0"
                      >
                        <span className="min-w-0">
                          <span className="block truncate text-[13.5px] font-medium text-[#181c1d]">
                            {o.counterparty}
                          </span>
                          <span className="block truncate text-[11.5px] text-[#7d838a]">
                            {o.purpose}
                          </span>
                        </span>
                        <span
                          className={`shrink-0 text-[13.5px] font-semibold ${
                            o.amount > 0 ? "text-[#0e7a6f]" : "text-[#181c1d]"
                          }`}
                        >
                          {o.amount > 0 ? "+" : "−"}
                          {new Intl.NumberFormat("ru-RU", {
                            minimumFractionDigits: 2,
                          }).format(Math.abs(o.amount))}{" "}
                          {o.currency}
                        </span>
                      </div>
                    ))}
                </div>
              ))}
            </div>
          </section>
        </div>
      </div>

      {/* Быстрый доступ к чату поддержки */}
      <button
        onClick={() => go({ name: "chat" })}
        aria-label="Чат с поддержкой"
        className="absolute bottom-7 right-4 z-10 flex h-[52px] w-[52px] cursor-pointer items-center justify-center rounded-full border border-white/70 bg-white/95 text-[#107f8c] shadow-[0_6px_20px_rgba(24,28,29,0.18)] backdrop-blur transition-transform active:scale-95"
      >
        <MessageCircle size={22} strokeWidth={1.8} />
      </button>
    </div>
  );
}
