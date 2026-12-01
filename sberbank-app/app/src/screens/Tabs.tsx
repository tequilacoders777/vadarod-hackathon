import { useState } from "react";
import { Search, SlidersHorizontal, FileText, Globe, Flag, Users, TreePine, Percent, Vault, PenLine } from "lucide-react";
import { documents, createDocTypes, services } from "../data/mock";
import { formatMoney } from "../lib/format";
import { StatusBadge } from "../components/ui-kit";
import type { Screen } from "../types";

const docIcons: Record<string, typeof FileText> = {
  file: FileText,
  globe: Globe,
  flag: Flag,
  users: Users,
  tree: TreePine,
  percent: Percent,
  vault: Vault,
  edit: PenLine,
};

export function DocumentsScreen({ go }: { go: (s: Screen) => void }) {
  const [filter, setFilter] = useState("Все");
  const [query, setQuery] = useState("");
  const filters = ["Все", "На подпись", "В обработке", "Исполнен", "Черновик"];

  const list = documents.filter(
    (d) =>
      (filter === "Все" || d.status === filter) &&
      (query === "" ||
        d.counterparty.toLowerCase().includes(query.toLowerCase()) ||
        d.type.toLowerCase().includes(query.toLowerCase()))
  );

  return (
    <div className="flex h-full flex-col bg-app">
      <header className="shrink-0 bg-white px-4 pb-2 pt-3">
        <h1 className="font-display text-[20px] font-semibold text-[#181c1d]">Документы</h1>
        <div className="mt-3 flex items-center gap-2 rounded-xl bg-[#f2f4f7] px-3">
          <Search size={18} className="shrink-0 text-[#7d838a]" />
          <input
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Поиск по документам"
            className="h-11 w-full bg-transparent text-[15px] outline-none placeholder:text-[#b2b8bf]"
          />
          <button
            aria-label="Фильтры"
            className="flex h-9 w-9 cursor-pointer items-center justify-center text-[#107f8c] active:opacity-60"
          >
            <SlidersHorizontal size={18} />
          </button>
        </div>
      </header>

      <div className="flex shrink-0 gap-2 overflow-x-auto bg-white px-4 pb-3 pt-1 no-scrollbar">
        {filters.map((f) => (
          <button
            key={f}
            onClick={() => setFilter(f)}
            className={`shrink-0 cursor-pointer rounded-full px-3.5 py-1.5 text-[13px] font-medium transition-colors ${
              filter === f
                ? "bg-[#107f8c] text-white"
                : "bg-[#f2f4f7] text-[#5d5f5f] active:bg-[#e4e8eb]"
            }`}
          >
            {f}
          </button>
        ))}
      </div>

      <div className="flex-1 overflow-y-auto no-scrollbar">
        {list.length === 0 && (
          <div className="flex flex-col items-center px-6 pt-16 text-center">
            <FileText size={40} className="text-[#d0d7dd]" />
            <p className="mt-3 text-[14px] text-[#7d838a]">Документы не найдены</p>
          </div>
        )}
        {list.map((d) => (
          <button
            key={d.id}
            onClick={() => go({ name: "docs" })}
            className="flex w-full cursor-pointer items-center gap-3 border-b border-[#f2f4f7] bg-white px-4 py-3 text-left active:bg-[#f6fafb]"
          >
            <span className="flex h-10 w-10 shrink-0 items-center justify-center rounded-full bg-[#eef6f7] text-[#107f8c]">
              <FileText size={18} strokeWidth={1.8} />
            </span>
            <span className="min-w-0 flex-1">
              <span className="flex items-center justify-between gap-2">
                <span className="truncate text-[14px] font-medium text-[#181c1d]">{d.counterparty}</span>
                <span className="shrink-0 text-[14px] font-semibold text-[#181c1d]">
                  {formatMoney(d.amount, d.currency)}
                </span>
              </span>
              <span className="mt-1 flex items-center justify-between gap-2">
                <span className="truncate text-[12px] text-[#7d838a]">
                  {d.type} · {d.date}
                </span>
                <StatusBadge status={d.status} />
              </span>
            </span>
          </button>
        ))}
        <div className="h-4" />
      </div>
    </div>
  );
}

export function CreateScreen({ go }: { go: (s: Screen) => void }) {
  return (
    <div className="flex h-full flex-col bg-app">
      <header className="shrink-0 bg-white px-4 pb-3 pt-3">
        <h1 className="font-display text-[20px] font-semibold text-[#181c1d]">Создать документ</h1>
      </header>
      <div className="flex-1 overflow-y-auto no-scrollbar p-3">
        <div className="grid grid-cols-2 gap-3">
          {createDocTypes.map((t) => {
            const Icon = docIcons[t.icon] ?? FileText;
            return (
              <button
                key={t.id}
                onClick={() =>
                  go(t.id === "erip" ? { name: "erip" } : { name: "payment" })
                }
                className="flex cursor-pointer flex-col rounded-2xl bg-white p-4 text-left shadow-[0_1px_2px_rgba(24,28,29,0.05)] transition-transform active:scale-[0.97]"
              >
                <span className="flex h-11 w-11 items-center justify-center rounded-xl bg-[#eef6f7] text-[#107f8c]">
                  <Icon size={22} strokeWidth={1.8} />
                </span>
                <span className="mt-3 text-[14px] font-semibold leading-4 text-[#181c1d]">
                  {t.title}
                </span>
                <span className="mt-1 text-[11px] leading-4 text-[#7d838a]">{t.subtitle}</span>
              </button>
            );
          })}
        </div>
        <div className="h-4" />
      </div>
    </div>
  );
}

export function ProductsScreen({ go }: { go: (s: Screen) => void }) {
  const iconMap = docIcons;
  return (
    <div className="flex h-full flex-col bg-app">
      <header className="shrink-0 bg-white px-4 pb-3 pt-3">
        <h1 className="font-display text-[20px] font-semibold text-[#181c1d]">
          Продукты и сервисы
        </h1>
      </header>
      <div className="flex-1 overflow-y-auto no-scrollbar">
        {services.map((s) => {
          const Icon = iconMap[s.icon] ?? FileText;
          return (
            <button
              key={s.id}
              onClick={() => go(s.id === "erip" ? { name: "erip" } : { name: "products" })}
              className="flex w-full cursor-pointer items-center gap-3 border-b border-[#f2f4f7] bg-white px-4 py-3.5 text-left active:bg-[#f6fafb]"
            >
              <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-[#eef6f7] text-[#107f8c]">
                <Icon size={21} strokeWidth={1.8} />
              </span>
              <span className="min-w-0 flex-1">
                <span className="block text-[14px] font-medium text-[#181c1d]">{s.title}</span>
                <span className="block text-[12px] text-[#7d838a]">{s.subtitle}</span>
              </span>
            </button>
          );
        })}
        <div className="h-4" />
      </div>
    </div>
  );
}
