import {
  User,
  Settings,
  Phone,
  Star,
  Info,
  LogOut,
  ChevronRight,
  LineChart,
  MapPin,
  GraduationCap,
  Newspaper,
} from "lucide-react";
import { company } from "../data/mock";
import { useSnapshot } from "../lib/bank";
import type { Screen } from "../types";

export function MoreScreen({
  go,
  onLogout,
}: {
  go: (s: Screen) => void;
  onLogout: () => void;
}) {
  const { profile } = useSnapshot();
  const clientName = profile?.name ?? company.name;
  const clientUnp = profile ? profile.unp : company.unp;
  const initials = clientName
    .trim()
    .split(/\s+/)
    .map((w) => w.charAt(0).toUpperCase())
    .slice(0, 2)
    .join("");
  const groups = [
    [
      { icon: User, title: "Профиль организации", sub: clientUnp ? `УНП ${clientUnp}` : "", to: { name: "profile" } as Screen },
      { icon: Settings, title: "Настройки", sub: "Вход, уведомления, отображение", to: { name: "settings" } as Screen },
    ],
    [
      { icon: LineChart, title: "Курсы валют", sub: "Покупка и продажа", to: { name: "rates" } as Screen },
      { icon: MapPin, title: "Отделения на карте", sub: "Адреса и режим работы", to: { name: "contacts" } as Screen },
      { icon: Newspaper, title: "Новости", sub: "Акции, предложения, изменения в работе", to: { name: "more" } as Screen },
      { icon: GraduationCap, title: "Обучение", sub: "Инструкции по работе с приложением", to: { name: "more" } as Screen },
    ],
    [
      { icon: Phone, title: "Контакты банка", sub: "", to: { name: "contacts" } as Screen },
      { icon: Star, title: "Оценить приложение", sub: "", to: { name: "more" } as Screen },
      { icon: Info, title: "О приложении", sub: "Версия 3.0.36 (132)", to: { name: "more" } as Screen },
    ],
  ];

  return (
    <div className="flex h-full flex-col bg-app">
      <header className="shrink-0 bg-white px-4 pb-3 pt-3">
        <h1 className="font-display text-[20px] font-semibold text-[#181c1d]">Информация</h1>
      </header>
      <div className="flex-1 overflow-y-auto no-scrollbar">
        <div className="flex items-center gap-3 bg-white px-4 py-4">
          <span className="flex h-12 w-12 items-center justify-center rounded-full bg-[#107f8c] font-display text-[18px] font-semibold text-white">
            {initials}
          </span>
          <div className="min-w-0">
            <div className="truncate text-[15px] font-semibold text-[#181c1d]">{clientName}</div>
            <div className="text-[12px] text-[#7d838a]">Клиент-менеджер: {company.manager}</div>
          </div>
        </div>

        {groups.map((g, gi) => (
          <div key={gi} className="mt-2 bg-white">
            {g.map((item) => (
              <button
                key={item.title}
                onClick={() => go(item.to)}
                className="flex w-full cursor-pointer items-center gap-3 border-b border-[#f2f4f7] px-4 py-3 text-left last:border-0 active:bg-[#f6fafb]"
              >
                <item.icon size={20} className="shrink-0 text-[#107f8c]" strokeWidth={1.8} />
                <span className="min-w-0 flex-1">
                  <span className="block text-[14px] font-medium text-[#181c1d]">{item.title}</span>
                  {item.sub && <span className="block text-[12px] text-[#7d838a]">{item.sub}</span>}
                </span>
                <ChevronRight size={18} className="shrink-0 text-[#b2b8bf]" />
              </button>
            ))}
          </div>
        ))}

        <button
          onClick={onLogout}
          className="mt-2 flex w-full cursor-pointer items-center gap-3 bg-white px-4 py-3.5 text-left active:bg-[#f6fafb]"
        >
          <LogOut size={20} className="text-[#db1237]" strokeWidth={1.8} />
          <span className="text-[14px] font-medium text-[#db1237]">Выйти из учётной записи</span>
        </button>
        <div className="h-6" />
      </div>
    </div>
  );
}
