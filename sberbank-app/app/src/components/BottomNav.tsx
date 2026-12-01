import {
  Home,
  FileText,
  PlusCircle,
  LayoutGrid,
  Sparkles,
} from "lucide-react";

export type TabId = "main" | "docs" | "create" | "products" | "agent";

export const tabs: { id: TabId; label: string; icon: typeof Home }[] = [
  { id: "main", label: "Главная", icon: Home },
  { id: "docs", label: "Документы", icon: FileText },
  { id: "create", label: "Создать", icon: PlusCircle },
  { id: "products", label: "Продукты", icon: LayoutGrid },
  { id: "agent", label: "ИИ-агент", icon: Sparkles },
];

export function BottomNav({
  active,
  onChange,
}: {
  active: TabId;
  onChange: (t: TabId) => void;
}) {
  return (
    <nav
      className="shrink-0 border-t border-[#e4e8eb] bg-white/95 backdrop-blur"
      style={{ paddingBottom: "env(safe-area-inset-bottom)" }}
      aria-label="Основная навигация"
    >
      <div className="flex h-16 items-stretch">
        {tabs.map((t) => {
          const Icon = t.icon;
          const isActive = active === t.id;
          return (
            <button
              key={t.id}
              onClick={() => onChange(t.id)}
              aria-label={t.label}
              aria-current={isActive ? "page" : undefined}
              className="flex flex-1 cursor-pointer flex-col items-center justify-center gap-0.5 transition-colors duration-150 focus-visible:outline-2 focus-visible:outline-offset-[-2px] focus-visible:outline-[#107f8c] active:bg-[#f2f4f7]"
            >
              <Icon
                size={24}
                strokeWidth={isActive ? 2.2 : 1.8}
                color={isActive ? "#107f8c" : "#7d838a"}
              />
              <span
                className={`text-[10px] leading-3 ${
                  isActive ? "font-semibold text-[#107f8c]" : "text-[#7d838a]"
                }`}
              >
                {t.label}
              </span>
            </button>
          );
        })}
      </div>
    </nav>
  );
}
