import { useSnapshot } from "../lib/bank";
import { useState } from "react";
import {
  Search,
  SlidersHorizontal,
  FileText,
  Briefcase,
  Repeat,
  Zap,
  ChevronsRight,
  MonitorSmartphone,
  Undo2,
  CreditCard,
  Globe,
  Flag,
  Coins,
  BriefcaseBusiness,
  Handshake,
  ArrowUpRight,
  ChevronRight,
} from "lucide-react";
import type { PaymentItem } from "../data/mock";
import { formatMoney } from "../lib/format";
import { StatusBadge } from "../components/ui-kit";
import type { Screen } from "../types";

export function DocumentsScreen({ go }: { go: (s: Screen) => void }) {
  const { documents } = useSnapshot();
  const [filter, setFilter] = useState("Все");
  const [query, setQuery] = useState("");
  const filters = ["Все", "На подпись", "В обработке", "Исполнен", "Черновик"];

  const list = documents.filter(
    (d) =>
      (filter === "Все" || d.status === filter) &&
      (query === "" ||
        d.counterparty.toLowerCase().includes(query.toLowerCase()) ||
        d.type.toLowerCase().includes(query.toLowerCase())),
  );

  return (
    <div className="flex h-full flex-col bg-app">
      <header className="shrink-0 bg-white px-4 pb-2 pt-3">
        <h1 className="font-display text-[20px] font-semibold text-[#181c1d]">
          Документы
        </h1>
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
            <p className="mt-3 text-[14px] text-[#7d838a]">
              Документы не найдены
            </p>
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
                <span className="truncate text-[14px] font-medium text-[#181c1d]">
                  {d.counterparty}
                </span>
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

const payIcons: Record<string, typeof FileText> = {
  briefcase: Briefcase,
  repeat: Repeat,
  zap: Zap,
  erip: ChevronsRight,
  monitor: MonitorSmartphone,
  income: Undo2,
  card: CreditCard,
  globe: Globe,
  flag: Flag,
};

function PaymentRow({
  item,
  go,
}: {
  item: PaymentItem;
  go: (s: Screen) => void;
}) {
  const Icon = payIcons[item.icon] ?? FileText;
  return (
    <button
      onClick={() =>
        go(item.to === "erip" ? { name: "erip" } : { name: "payment" })
      }
      className="flex w-full cursor-pointer items-center gap-3.5 border-b border-[#f2f4f7] px-4 py-3.5 text-left last:border-0 active:bg-[#f6fafb]"
    >
      <Icon size={24} strokeWidth={1.8} className="shrink-0 text-[#107f8c]" />
      <span className="min-w-0 flex-1">
        <span className="block text-[15px] font-medium text-[#181c1d]">
          {item.title}
        </span>
        {item.sub && (
          <span className="block text-[12px] text-[#7d838a]">{item.sub}</span>
        )}
      </span>
    </button>
  );
}

export function CreateScreen({ go }: { go: (s: Screen) => void }) {
  const { catalog: { paymentRub, paymentFx } } = useSnapshot();
  const [tab, setTab] = useState<"rub" | "fx">("rub");
  const groups = tab === "rub" ? paymentRub : paymentFx;

  return (
    <div className="bg-aurora-soft relative flex h-full flex-col overflow-hidden">
      <div className="pointer-events-none absolute inset-x-0 top-0 h-72 bg-[radial-gradient(85%_100%_at_50%_-10%,rgba(122,212,226,0.34),transparent_70%)]" />
      <div className="pointer-events-none absolute -right-24 bottom-24 h-60 w-60 rounded-full bg-[radial-gradient(circle,rgba(196,181,253,0.3),transparent_70%)] blur-xl" />

      <header className="relative z-10 shrink-0 px-4 pb-3 pt-4">
        <h1 className="text-center font-display text-[20px] font-semibold text-[#181c1d]">
          Платежи
        </h1>
        <p className="mt-0.5 text-center text-[11.5px] text-[#7d9398]">
          Быстрые и регулярные операции
        </p>
      </header>

      <div className="relative z-10 flex-1 overflow-y-auto no-scrollbar px-4 pb-4">
        <div className="rounded-[30px] border border-white/70 bg-[linear-gradient(160deg,rgba(255,255,255,0.9)_0%,rgba(244,252,252,0.68)_100%)] p-1.5 shadow-[0_18px_46px_rgba(20,50,70,0.1)] backdrop-blur-xl">
          <div className="flex rounded-full bg-[#eef4f6]/80 p-1 ring-1 ring-white/70">
            {(
              [
                ["rub", "Рублёвые"],
                ["fx", "Валютные"],
              ] as const
            ).map(([id, label]) => (
              <button
                key={id}
                onClick={() => setTab(id)}
                className={`flex-1 cursor-pointer rounded-full py-2 text-[13.5px] font-semibold transition-all duration-150 ${
                  tab === id
                    ? "bg-white text-[#181c1d] shadow-[0_3px_10px_rgba(20,50,60,0.1)]"
                    : "text-[#7d838a] active:opacity-70"
                }`}
              >
                {label}
              </button>
            ))}
          </div>
          <div className="mt-1.5">
            {groups[0].map((item) => (
              <PaymentRow key={item.id} item={item} go={go} />
            ))}
          </div>
        </div>
        {groups.slice(1).map((g, gi) => (
          <div
            key={gi}
            className="mt-3 rounded-[26px] border border-white/70 bg-[linear-gradient(155deg,rgba(255,255,255,0.92)_0%,rgba(244,252,252,0.72)_100%)] shadow-[0_12px_34px_rgba(20,50,70,0.08)] backdrop-blur-xl"
          >
            {g.map((item) => (
              <PaymentRow key={item.id} item={item} go={go} />
            ))}
          </div>
        ))}
        <div className="h-4" />
      </div>
    </div>
  );
}

const groupIcons = {
  finance: Coins,
  service: BriefcaseBusiness,
  business: Handshake,
};

/* Градиентные «обложки» продуктов вместо однотонных плашек */
const financeSkin: Record<
  string,
  { grow: string; ink: string; arrow: string }
> = {
  deposits: {
    grow: "from-[#eafcf6] via-[#b4efdd] to-[#63cfba]",
    ink: "text-[#083835]",
    arrow: "text-[#0b5f58]/50",
  },
  credits: {
    grow: "from-[#e9f5ff] via-[#b7dbff] to-[#6fb9f6]",
    ink: "text-[#0e3453]",
    arrow: "text-[#1e5c8c]/50",
  },
  cards: {
    grow: "from-[#f6efff] via-[#dcc7ff] to-[#b491f7]",
    ink: "text-[#2c1b4d]",
    arrow: "text-[#5b3f92]/50",
  },
  request: {
    grow: "from-[#fff6ee] via-[#ffd5ba] to-[#ffae86]",
    ink: "text-[#532410]",
    arrow: "text-[#a05a32]/50",
  },
};

const serviceSkin: Record<
  string,
  { grow: string; ink: string; arrow: string }
> = {
  "new-acc": {
    grow: "from-[#eefdf4] via-[#c2f6d6] to-[#7ddda4]",
    ink: "text-[#0f3c24]",
    arrow: "text-[#1d6b41]/50",
  },
  packages: {
    grow: "from-[#ecfaff] via-[#bfeaff] to-[#72d0f4]",
    ink: "text-[#0c3548]",
    arrow: "text-[#1b6480]/50",
  },
  cert: {
    grow: "from-[#f8f1ff] via-[#e6d0ff] to-[#c9a3fd]",
    ink: "text-[#33205a]",
    arrow: "text-[#66439b]/50",
  },
};

function SectionLabel({
  icon: Icon,
  title,
  count,
  tint,
}: {
  icon: typeof Coins;
  title: string;
  count?: string;
  tint: string;
}) {
  return (
    <div className="relative flex items-center gap-2 px-0.5 pb-2.5 pt-0.5">
      <span
        className={`flex h-7 w-7 items-center justify-center rounded-[10px] bg-gradient-to-br text-white shadow-[0_4px_12px_rgba(20,70,70,0.18)] ${tint}`}
      >
        <Icon size={15} strokeWidth={1.9} />
      </span>
      <span className="text-[11px] font-semibold uppercase tracking-[0.16em] text-[#4f666b]">
        {title}
      </span>
      {count && (
        <span className="ml-auto rounded-full bg-white/60 px-2 py-0.5 text-[10px] font-medium text-[#7d9398]">
          {count}
        </span>
      )}
    </div>
  );
}

function ProductTile({
  title,
  emoji,
  grow,
  ink,
  arrow,
  className,
  onClick,
}: {
  title: string;
  emoji: string;
  grow: string;
  ink: string;
  arrow: string;
  className?: string;
  onClick: () => void;
}) {
  return (
    <button
      onClick={onClick}
      className={`tile-sheen relative cursor-pointer overflow-hidden rounded-[22px] bg-gradient-to-br ${grow} p-3.5 text-left shadow-[0_10px_24px_rgba(20,60,70,0.12)] ring-1 ring-white/60 transition-transform duration-150 active:scale-[0.97] ${className ?? ""}`}
    >
      <span className="pointer-events-none absolute -right-9 -top-10 h-28 w-28 rounded-full bg-white/35 blur-md" />
      <span className="relative z-10 flex items-start justify-between gap-2">
        <span className={`text-[13px] font-semibold leading-4 ${ink}`}>
          {title}
        </span>
        <span
          className={`flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-white/50 backdrop-blur-sm ${arrow}`}
        >
          <ArrowUpRight size={12} strokeWidth={2.2} />
        </span>
      </span>
      <span className="pointer-events-none absolute -bottom-2 -right-1 text-[48px] leading-none drop-shadow-[0_6px_12px_rgba(0,0,0,0.16)]">
        {emoji}
      </span>
    </button>
  );
}

export function ProductsScreen({ go }: { go: (s: Screen) => void }) {
  const { catalog: { productFinance, productService, productBusiness } } = useSnapshot();
  return (
    <div className="bg-aurora-soft relative flex h-full flex-col overflow-hidden">
      {/* Световые пятна — объединяют весь экран в одну композицию */}
      <div className="pointer-events-none absolute inset-x-0 top-0 h-80 bg-[radial-gradient(85%_100%_at_50%_-10%,rgba(122,212,226,0.4),transparent_70%)]" />
      <div className="soft-float pointer-events-none absolute -left-24 top-40 h-64 w-64 rounded-full bg-[radial-gradient(circle,rgba(196,181,253,0.35),transparent_70%)] blur-xl" />
      <div className="pointer-events-none absolute -right-24 bottom-10 h-64 w-64 rounded-full bg-[radial-gradient(circle,rgba(167,243,208,0.35),transparent_70%)] blur-xl" />

      <header className="relative z-10 shrink-0 px-4 pb-2 pt-4">
        <h1 className="text-center font-display text-[20px] font-semibold text-[#181c1d]">
          Продукты и сервисы
        </h1>
        <p className="mt-0.5 text-center text-[11.5px] text-[#7d9398]">
          Всё для бизнеса — в одном месте
        </p>
      </header>

      <div className="relative z-10 flex-1 overflow-y-auto no-scrollbar px-4 pb-4">
        {/* Единая стеклянная витрина банка */}
        <div className="relative overflow-hidden rounded-[30px] border border-white/70 bg-[linear-gradient(160deg,rgba(255,255,255,0.85)_0%,rgba(255,255,255,0.6)_100%)] p-3.5 shadow-[0_20px_50px_rgba(20,50,70,0.12)] backdrop-blur-xl">
          <div className="pointer-events-none absolute -right-14 -top-16 h-44 w-44 rounded-full bg-[radial-gradient(circle,rgba(122,212,226,0.35),transparent_70%)] blur-lg" />

          <SectionLabel
            icon={groupIcons.finance}
            title="Финансы"
            count="04"
            tint="from-[#67d4de] to-[#107f8c]"
          />
          <div className="grid grid-cols-2 gap-2.5">
            {productFinance.map((p) => {
              const skin = financeSkin[p.id] ?? financeSkin.deposits;
              return (
                <ProductTile
                  key={p.id}
                  title={p.title}
                  emoji={p.emoji}
                  grow={skin.grow}
                  ink={skin.ink}
                  arrow={skin.arrow}
                  className="h-[112px]"
                  onClick={() => go({ name: "products" })}
                />
              );
            })}
          </div>

          <div className="my-4 h-px bg-gradient-to-r from-transparent via-[#0e7a6f]/18 to-transparent" />

          <SectionLabel
            icon={groupIcons.service}
            title="Обслуживание"
            count="03"
            tint="from-[#8cc3f8] to-[#4f6fd8]"
          />
          <div className="grid grid-cols-3 gap-2.5">
            {productService.map((p) => {
              const skin = serviceSkin[p.id] ?? serviceSkin["new-acc"];
              return (
                <ProductTile
                  key={p.id}
                  title={p.title}
                  emoji={p.emoji}
                  grow={skin.grow}
                  ink={skin.ink}
                  arrow={skin.arrow}
                  className="h-[108px]"
                  onClick={() => go({ name: "products" })}
                />
              );
            })}
          </div>
        </div>

        {/* Сервисы для бизнеса */}
        <div className="mt-5 flex items-center gap-2 px-1">
          <span className="flex h-7 w-7 items-center justify-center rounded-[10px] bg-gradient-to-br from-[#f4b8c8] to-[#b5507a] text-white shadow-[0_4px_12px_rgba(90,30,60,0.18)]">
            <groupIcons.business size={15} strokeWidth={1.9} />
          </span>
          <span className="text-[11px] font-semibold uppercase tracking-[0.16em] text-[#4f666b]">
            Сервисы для бизнеса
          </span>
          <span className="ml-auto rounded-full bg-white/60 px-2 py-0.5 text-[10px] font-medium text-[#7d9398]">
            07
          </span>
        </div>

        <div className="mt-2.5 flex flex-col gap-2.5">
          {productBusiness.map((p) => (
            <button
              key={p.id}
              onClick={() => go({ name: "products" })}
              className="group relative flex w-full cursor-pointer items-center gap-3.5 overflow-hidden rounded-[24px] border border-white/70 bg-[linear-gradient(135deg,rgba(255,255,255,0.94)_0%,rgba(240,250,249,0.78)_100%)] p-3.5 text-left shadow-[0_8px_24px_rgba(20,50,55,0.09)] backdrop-blur transition-transform duration-150 active:scale-[0.98]"
            >
              <span className="pointer-events-none absolute -right-8 -top-10 h-24 w-24 rounded-full bg-[#7ad4e2]/20 blur-md transition-opacity group-active:opacity-100" />
              <span className="flex h-[54px] w-[54px] shrink-0 items-center justify-center rounded-[18px] bg-[linear-gradient(145deg,#f0fdfb_0%,#d3f2f4_55%,#b9e2ea_100%)] text-[26px] shadow-[inset_0_1px_0_rgba(255,255,255,0.9),0_4px_12px_rgba(20,80,80,0.1)] ring-1 ring-white/80">
                {p.emoji}
              </span>
              <span className="min-w-0 flex-1">
                <span className="flex flex-wrap items-center gap-1.5">
                  <span className="text-[14.5px] font-semibold text-[#181c1d]">
                    {p.title}
                  </span>
                  {p.badge && (
                    <span
                      className={`rounded-full px-2 py-[1px] text-[9px] font-semibold text-white shadow-[0_3px_8px_rgba(0,0,0,0.12)] ${
                        p.badge === "Хит"
                          ? "bg-[linear-gradient(120deg,#ffb347,#f08a00)]"
                          : "bg-[linear-gradient(120deg,#63b8ff,#2f7ff4)]"
                      }`}
                    >
                      {p.badge}
                    </span>
                  )}
                </span>
                <span className="mt-0.5 block text-[11.5px] leading-4 text-[#7d8f94]">
                  {p.sub}
                </span>
              </span>
              <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-[#eef7f7]/80 text-[#107f8c]/60">
                <ChevronRight size={15} strokeWidth={2} />
              </span>
            </button>
          ))}
        </div>
        <div className="h-4" />
      </div>
    </div>
  );
}
