import type { Snapshot } from "./bank";

// Dashboard versions may return the snapshot directly or in an envelope.
// Never enter the banking screens with a partial response or an empty account.
export function readSnapshot(value: unknown): Snapshot {
  const envelope = value as { snapshot?: unknown } | null;
  const data = (envelope?.snapshot ?? value) as Snapshot | null;
  if (
    !data || data.simulation !== true ||
    !Array.isArray(data.accounts) || data.accounts.length === 0 ||
    !Array.isArray(data.operations) || !Array.isArray(data.documents) ||
    !data.catalog || typeof data.catalog.company?.name !== "string" ||
    ![data.catalog.banners, data.catalog.paymentRub, data.catalog.paymentFx, data.catalog.productFinance, data.catalog.productService, data.catalog.productBusiness, data.catalog.eripTree, data.catalog.chatMessages, data.catalog.notifications, data.catalog.exchangeRates].every(Array.isArray) ||
    data.accounts.some(a => !a || typeof a.id !== "string" ||
      typeof a.number !== "string" || typeof a.name !== "string" ||
      typeof a.currency !== "string" || !Number.isFinite(a.balance))
  ) {
    throw new Error("Не удалось загрузить данные демо-счёта. Повторите подключение.");
  }
  return data;
}
