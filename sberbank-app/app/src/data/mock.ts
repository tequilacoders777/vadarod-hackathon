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
  name: 'ИП «Демо Индивидуальный»',
  holder: "Цебрук Дмитрий",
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

export interface Operation {
  id: string;
  date: string;
  counterparty: string;
  purpose: string;
  amount: number; // + поступление, − списание
  currency: "BYN" | "USD" | "EUR" | "RUB";
}

export const operations: Operation[] = [
  { id: "o1", date: "02.12.2026", counterparty: "ОАО «Монолит»", purpose: "Оплата по счёту № 118", amount: 12300, currency: "BYN" },
  { id: "o2", date: "02.12.2026", counterparty: "ООО «БелСтройМонтаж»", purpose: "Оплата поставки материалов", amount: -4250, currency: "BYN" },
  { id: "o3", date: "01.12.2026", counterparty: "ИМНС по Советскому району", purpose: "Налог на прибыль", amount: -1912.75, currency: "BYN" },
  { id: "o4", date: "01.12.2026", counterparty: "ЧУП «Логистик Плюс»", purpose: "Транспортные услуги", amount: -740, currency: "BYN" },
  { id: "o5", date: "28.11.2026", counterparty: "ОАО «Хороший Контрагент»", purpose: "Оплата поставки", amount: -1535, currency: "BYN" },
  { id: "o6", date: "28.11.2026", counterparty: "Shenzhen Trade Co., Ltd", purpose: "Валютный платёж по контракту", amount: -5600, currency: "USD" },
  { id: "o7", date: "27.11.2026", counterparty: "ИП Цебрук Д. А.", purpose: "Личный доход ИП", amount: 800, currency: "BYN" },
  { id: "o8", date: "26.11.2026", counterparty: "Белтелеком", purpose: "ЕРИП · связь", amount: -89.9, currency: "BYN" },
];

export const documents: DocItem[] = [
  { id: "d1", type: "Платёжное поручение", date: "01.12.2026", counterparty: "ООО «БелСтройМонтаж»", amount: 4250.0, currency: "BYN", status: "Исполнен" },
  { id: "d2", type: "Зарплатная ведомость", date: "01.12.2026", counterparty: "18 сотрудников", amount: 28740.3, currency: "BYN", status: "На подпись" },
  { id: "d3", type: "Валютный платёж", date: "28.11.2026", counterparty: "Shenzhen Trade Co., Ltd", amount: 5600.0, currency: "USD", status: "В обработке" },
  { id: "d4", type: "Платёжное поручение", date: "27.11.2026", counterparty: "ИМНС по Советскому району", amount: 1912.75, currency: "BYN", status: "Исполнен" },
  { id: "d5", type: "ЕРИП", date: "26.11.2026", counterparty: "Белтелеком", amount: 89.9, currency: "BYN", status: "Исполнен" },
  { id: "d6", type: "Платёжное поручение", date: "25.11.2026", counterparty: "ЧУП «Логистик Плюс»", amount: 740.0, currency: "BYN", status: "Отклонён" },
  { id: "d7", type: "Заявка на депозит", date: "24.11.2026", counterparty: "Открытие депозита 3,5%", amount: 50000.0, currency: "BYN", status: "Черновик" },
];

export interface PaymentItem {
  id: string;
  title: string;
  sub?: string;
  icon: string;
  to: "payment" | "erip";
}

export const paymentRub: PaymentItem[][] = [
  [
    { id: "rb", title: "Внутри РБ", sub: "В белорусских рублях", icon: "briefcase", to: "payment" },
    { id: "own", title: "Между своими счетами", icon: "repeat", to: "payment" },
    { id: "instant", title: "Мгновенный платёж", sub: "24/7", icon: "zap", to: "payment" },
    { id: "erip", title: "ЕРИП", sub: "Оплата госпошлины", icon: "erip", to: "erip" },
  ],
  [
    { id: "salary", title: "Зарплата", sub: "Выплаты физическим лицам", icon: "monitor", to: "payment" },
    { id: "ip", title: "Личный доход ИП", icon: "income", to: "payment" },
  ],
  [
    { id: "card", title: "Перевод на карту", sub: "Для владельцев корпокарт", icon: "card", to: "payment" },
  ],
];

export const paymentFx: PaymentItem[][] = [
  [
    { id: "swift", title: "За пределы РБ", sub: "Платёж в иностранной валюте", icon: "globe", to: "payment" },
    { id: "rf", title: "Платёж в РФ", sub: "В российских рублях", icon: "flag", to: "payment" },
  ],
  [
    { id: "convert", title: "Конвертация валют", sub: "Обмен между своими счетами", icon: "repeat", to: "payment" },
  ],
];

export const productFinance = [
  { id: "deposits", title: "Депозиты", emoji: "🐷" },
  { id: "credits", title: "Кредиты", emoji: "💰" },
  { id: "cards", title: "Карты", emoji: "💳" },
  { id: "request", title: "Заявка на продукт", emoji: "✈️" },
];

export const productService = [
  { id: "new-acc", title: "Новый счёт", emoji: "🌱" },
  { id: "packages", title: "Пакеты услуг", emoji: "🛍️" },
  { id: "cert", title: "Выдача справки", emoji: "📋" },
];

export const productBusiness = [
  { id: "credit-limit", title: "Кредитные возможности", sub: "Узнайте доступный кредитный лимит", emoji: "📈", badge: "Новый" },
  { id: "kyc", title: "Проверка контрагента", sub: "Проверяйте, а не рискуйте", emoji: "🔍", badge: "Хит" },
  { id: "salary", title: "Зарплатный проект", sub: "Зачисляйте зарплату на выгодных условиях", emoji: "🧲" },
  { id: "acquiring", title: "Эквайринг", sub: "Решение для приёма платежей", emoji: "💳", badge: "Хит" },
  { id: "inkass", title: "Самоинкассация", sub: "Пополняйте наличными в банкоматах без ожидания", emoji: "🏧" },
  { id: "bittax", title: "BitTax", sub: "Сервис по автоматическому бухгалтерскому учёту", emoji: "🧮", badge: "Новый" },
  { id: "insales", title: "Платформа inSales", sub: "Интернет-магазин без программистов", emoji: "🛒" },
];

export const banners = [
  { id: "b1", title: "Узнать кредитные возможности", emoji: "💰", cls: "from-[#0e7a8c] to-[#09505a] text-white" },
  { id: "b2", title: "Депозиты", emoji: "🐷", cls: "from-[#67d4de] to-[#1d9a94] text-white" },
  { id: "b3", title: "Пакет услуг", emoji: "🛍️", cls: "from-[#c4b5fd] to-[#f0c0e8] text-[#181c1d]" },
  { id: "b4", title: "Реферальная программа", emoji: "🤝", cls: "from-[#7ad4e2] to-[#4f46a8] text-white" },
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
