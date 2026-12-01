export function formatMoney(value: number, currency: string): string {
  const sym: Record<string, string> = { BYN: "Br", USD: "$", EUR: "€", RUB: "₽" };
  const s = new Intl.NumberFormat("ru-RU", {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(Math.abs(value));
  return `${value < 0 ? "−" : ""}${s} ${sym[currency] ?? currency}`;
}

export function maskAccount(num: string): string {
  const digits = num.replace(/\s/g, "");
  return `…${digits.slice(-4)}`;
}
