export interface Account {
  id: string;
  name: string;
  number: string;
  currency: "BYN" | "USD" | "EUR" | "RUB";
  balance: number;
  favorite?: boolean;
  type: string;
}

export interface DocItem {
  id: string;
  type: string;
  date: string;
  counterparty: string;
  amount: number;
  currency: string;
  status: "Исполнен" | "На подпись" | "В обработке" | "Отклонён" | "Черновик";
}

export interface Service {
  id: string;
  title: string;
  subtitle: string;
  icon: string;
}

export const company = {
  name: 'ООО «Альфа Трейд»',
  unp: "193456789",
  manager: "Екатерина В.",
};

export const accounts: Account[] = [
  {
    id: "a1",
    name: "Расчётный счёт",
    number: "BY32 AKBB 3012 0000 4567 8900 0000",
    currency: "BYN",
    balance: 148_320.55,
    favorite: true,
    type: "Текущий (расчётный)",
  },
  {
    id: "a2",
    name: "Валютный счёт",
    number: "BY48 AKBB 3012 0000 4567 8900 0111",
    currency: "USD",
    balance: 12_480.0,
    type: "Текущий (расчётный)",
  },
  {
    id: "a3",
    name: "Валютный счёт",
    number: "BY91 AKBB 3012 0000 4567 8900 0222",
    currency: "EUR",
    balance: 3_205.4,
    type: "Текущий (расчётный)",
  },
];

export const currencySymbol: Record<string, string> = {
  BYN: "Br",
  USD: "$",
  EUR: "€",
  RUB: "₽",
};

export const documents: DocItem[] = [
  { id: "d1", type: "Платёжное поручение", date: "01.12.2026", counterparty: "ООО «БелСтройМонтаж»", amount: 4250.0, currency: "BYN", status: "Исполнен" },
  { id: "d2", type: "Зарплатная ведомость", date: "01.12.2026", counterparty: "18 сотрудников", amount: 28740.3, currency: "BYN", status: "На подпись" },
  { id: "d3", type: "Валютный платёж", date: "28.11.2026", counterparty: "Shenzhen Trade Co., Ltd", amount: 5600.0, currency: "USD", status: "В обработке" },
  { id: "d4", type: "Платёжное поручение", date: "27.11.2026", counterparty: "ИМНС по Советскому району", amount: 1912.75, currency: "BYN", status: "Исполнен" },
  { id: "d5", type: "ЕРИП", date: "26.11.2026", counterparty: "Белтелеком", amount: 89.9, currency: "BYN", status: "Исполнен" },
  { id: "d6", type: "Платёжное поручение", date: "25.11.2026", counterparty: "ЧУП «Логистик Плюс»", amount: 740.0, currency: "BYN", status: "Отклонён" },
  { id: "d7", type: "Заявка на депозит", date: "24.11.2026", counterparty: "Открытие депозита 3,5%", amount: 50000.0, currency: "BYN", status: "Черновик" },
];

export const createDocTypes = [
  { id: "payment", title: "Платёжное поручение", subtitle: "Платежи в BYN по Беларуси", icon: "file" },
  { id: "currency", title: "Валютный платёж", subtitle: "Платежи в иностранной валюте", icon: "globe" },
  { id: "rus", title: "Платёж в РФ", subtitle: "Переводы в российские банки", icon: "flag" },
  { id: "salary", title: "Зарплатная ведомость", subtitle: "Выплата заработной платы", icon: "users" },
  { id: "erip", title: "ЕРИП", subtitle: "Оплата услуг через ЕРИП", icon: "tree" },
  { id: "deposit", title: "Заявка на депозит", subtitle: "Размещение свободных средств", icon: "percent" },
  { id: "inkass", title: "Инкассация", subtitle: "Заявка на инкассацию наличных", icon: "vault" },
  { id: "arbitrary", title: "Произвольный документ", subtitle: "Свободная форма обращения", icon: "edit" },
];

export const services: Service[] = [
  { id: "tariffs", title: "Пакеты услуг", subtitle: "Тарифы для бизнеса", icon: "package" },
  { id: "deposit", title: "Депозиты", subtitle: "от 3,2% годовых", icon: "percent" },
  { id: "credit", title: "Кредиты", subtitle: "OneClick-кредит онлайн", icon: "credit" },
  { id: "acquiring", title: "Эквайринг", subtitle: "Торговый и интернет-эквайринг", icon: "terminal" },
  { id: "cards", title: "Бизнес-карты", subtitle: "Выпуск и управление картами", icon: "card" },
  { id: "erip", title: "ЕРИП", subtitle: "Платежи по дереву услуг", icon: "tree" },
  { id: "account", title: "Резервирование счёта", subtitle: "Открытие счёта онлайн", icon: "plus" },
  { id: "salary", title: "Зарплатный проект", subtitle: "Подключение и ведомости", icon: "users" },
  { id: "ip", title: "Регистрация ИП", subtitle: "Открыть ИП дистанционно", icon: "briefcase" },
];

export const banners = [
  { id: "b1", title: "Пакеты услуг", text: "Выгодные тарифы для вашего бизнеса", cta: "Подобрать" },
  { id: "b2", title: "Депозиты", text: "До 3,5% годовых в BYN", cta: "Открыть" },
  { id: "b3", title: "Кредиты", text: "Решение по заявке за 1 день", cta: "Оформить" },
  { id: "b4", title: "Резервирование счёта", text: "Номер счёта за 5 минут", cta: "Начать" },
];

export const chatMessages = [
  { id: "m1", from: "bank", text: "Здравствуйте! Чем могу помочь?", time: "10:02" },
  { id: "m2", from: "me", text: "Добрый день! Не прошёл платёж от 25.11", time: "10:05" },
  { id: "m3", from: "bank", text: "Платёж ЧУП «Логистик Плюс» отклонён: недостаточно средств. Пополните счёт и отправьте документ повторно.", time: "10:07" },
];

export const notifications = [
  { id: "n1", title: "Списание со счёта", text: "−4 250,00 Br · ООО «БелСтройМонтаж»", time: "09:41", unread: true },
  { id: "n2", title: "Документ на подпись", text: "Зарплатная ведомость ожидает подписания", time: "08:15", unread: true },
  { id: "n3", title: "Зачисление", text: "+12 300,00 Br · ОАО «Монолит»", time: "Вчера", unread: false },
];

export const eripTree = [
  { id: "e1", title: "Коммунальные услуги", children: ["Электроэнергия", "Водоснабжение", "Техобслуживание"] },
  { id: "e2", title: "Интернет и ТВ", children: ["Белтелеком", "А1", "МТС"] },
  { id: "e3", title: "Налоги и сборы", children: ["ИМНС", "ФСЗН", "Белгосстрах"] },
  { id: "e4", title: "Поставщики", children: ["По номеру счёта", "По УНП"] },
];

export const exchangeRates = [
  { code: "USD", buy: 3.2412, sell: 3.2680 },
  { code: "EUR", buy: 3.4510, sell: 3.4825 },
  { code: "RUB", buy: 3.6810, sell: 3.7440 },
];
