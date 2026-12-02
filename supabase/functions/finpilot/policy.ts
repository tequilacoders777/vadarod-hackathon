export const intents = [
  "search",
  "repeat",
  "repeat_forecast",
  "payment",
  "forecast",
  "balance",
  "explain",
  "cancel",
  "confirm",
  "clarify",
  "out_of_scope",
] as const;
export interface Plan {
  intent: (typeof intents)[number];
  peer: string;
  amount: string | null;
  purpose: string | null;
}
export const planSchema = {
  type: "object",
  properties: {
    intent: { type: "string", enum: intents },
    peer: { type: "string" },
    amount: { type: ["string", "null"] },
    purpose: { type: ["string", "null"] },
  },
  required: ["intent", "peer", "amount", "purpose"],
  additionalProperties: false,
};
const normalized = (s: string) =>
  s
    .toLowerCase()
    .replace(/ё/g, "е")
    .replace(/[«»"']/g, "")
    .replace(/\s+/g, " ")
    .trim();
function minorAmount(value: string): string | null {
  const clean=value.replace(/[ \u00a0\u202f]/g, "").replace(",", ".");
  if (!/^\d{1,7}(\.\d{1,2})?$/.test(clean)) return null;
  const [major,fraction=""]=clean.split(".");
  const cents=BigInt(major)*100n+BigInt(fraction.padEnd(2,"0"));
  return cents>0n && cents<=100000000n ? cents.toString() : null;
}
export function validatePlan(
  value: unknown,
  message: string,
  context: Partial<Plan> = {},
): Plan {
  if (!value || typeof value !== "object")
    throw new Error("INVALID_MODEL_PLAN");
  const p = { ...(value as Plan) };
  if (
    !intents.includes(p.intent) ||
    typeof p.peer !== "string" ||
    p.peer.length > 160 ||
    ![p.amount, p.purpose].every((v) => v === null || typeof v === "string")
  )
    throw new Error("INVALID_MODEL_PLAN");
  if (
    Object.keys(p).some(
      (k) => !["intent", "peer", "amount", "purpose"].includes(k),
    )
  )
    throw new Error("INVALID_MODEL_PLAN");
  const raw = normalized(message);
  const purposeAnswer = message.match(/^(?:назначение(?:\s+плат[её]жа)?\s*[:—-]?\s*|плат[её]ж\s+предназначен\s+для\s+)(.+)$/i)?.[1]?.trim() || (/^(?:оплата|закупка|покупка|для)\s/i.test(message.trim()) ? message.trim() : undefined);
  const amountAnswer = message.trim().match(/^(?:сумма\s*[:—-]?\s*)?(\d+(?:[ \u00a0\u202f]\d{3})*(?:[.,]\d{1,2})?)\s*(?:BYN|Br|р\.?|руб(?:лей|ля|ль|ли)?)?[.! ]*$/i)?.[1];
  const newTask = /(?:^|\s)(?:найди|покажи|повтори|повторить|переведи|перевести|отправь|создай|подготовь|новый|другой|теперь|баланс|прогноз)(?:\s|[,.!?]|$)/i.test(raw);
  const paymentAnswer = !!purposeAnswer || !!amountAnswer || /^(?:оплата|закупка|покупка|для)\s/i.test(raw) || /^(?:\d[).]\s*)?(?:ооо|одо|зао|оао|чуп)\s/i.test(raw);
  const sameTask = !!context.intent && !newTask && (
    context.intent === "payment" ? paymentAnswer : context.intent === p.intent
  );
  if (sameTask && context.intent === "payment") {
    p.intent = "payment";
    if (!p.peer) p.peer = context.peer || "";
    if (purposeAnswer) p.purpose = purposeAnswer;
    if (amountAnswer) p.amount = amountAnswer;
    if ((purposeAnswer || !/\d/.test(message)) && !p.amount) p.amount = context.amount || null;
    if (!p.purpose) p.purpose = context.purpose || null;
  }
  const peer = normalized(p.peer);
  // Random text or messages without any banking cue must never reach payment logic.
  const bankingCue =
    /плат|перевед|оплат|найд|баланс|прогноз|аренд|постав|сч[её]т|остат|деньг|хватит|повтор|выписк|получател|контрагент/i.test(
      message,
    );
  if (
    !bankingCue &&
    !sameTask &&
    ["search", "repeat", "repeat_forecast", "payment", "forecast"].includes(
      p.intent,
    )
  )
    return { intent: "clarify", peer: "", amount: null, purpose: null };
  const grounded = { ...p };
  const inherited = sameTask && peer === normalized(context.peer || "");
  const alias =
    (peer === "аренда" && /аренд/.test(raw)) ||
    (peer === "поставщик" && /постав/.test(raw));
  // The provider may classify language, but cannot invent a recipient or exact amount.
  if (
    peer &&
    !alias &&
    !inherited &&
    !raw.includes(peer.replace(/^(ооо|одо|зао|оао|чуп) /, ""))
  )
    grounded.peer = "";
  if (p.intent === "payment") {
    const proposed = p.amount === null ? null : minorAmount(p.amount);
    const numbers = [...message.matchAll(/(?<![-−–—\d])\d+(?:[ \u00a0\u202f]\d{3})*(?:[.,]\d{1,2})?/g)].map(m=>minorAmount(m[0]));
    const explicit = [...message.matchAll(/(?<![-−–—\d])(\d+(?:[ \u00a0\u202f]\d{3})*(?:[.,]\d{1,2})?)\s*(?:BYN|Br|р\.?|руб(?:лей|ля|ль|ли)?)(?![a-zа-я])/gi)]
      .map(m=>({text:m[1].replace(/[ \u00a0\u202f]/g,"").replace(",","."),minor:minorAmount(m[1])}));
    const unique = new Set(explicit.map(x=>x.minor));
    const invalid = /минус|[-−–—]\s*\d|\d[.,]\d{3,}|usd|eur|rub|доллар|евро|российск/i.test(message);
    if (invalid || unique.size>1) grounded.amount=null;
    else if (sameTask && purposeAnswer && context.amount && minorAmount(context.amount)) grounded.amount=context.amount;
    else if (explicit.length && explicit[0].minor!==null) {
      // Exact user-supplied currency amounts outrank the model's formatting or omission.
      grounded.amount=proposed===explicit[0].minor?p.amount:explicit[0].text;
    } else {
      const inheritedAmount=sameTask && context.amount!=null && minorAmount(context.amount)===proposed;
      if(proposed===null||(!numbers.includes(proposed)&&!inheritedAmount))grounded.amount=null;
      if (sameTask && !/\d/.test(message) && context.amount && minorAmount(context.amount)) grounded.amount=context.amount;
    }
  }
  if (
    p.purpose &&
    !normalized(message).includes(normalized(p.purpose)) &&
    !(sameTask && context.purpose === p.purpose)
  )
    grounded.purpose = null;
  return grounded;
}
export function localGate(message: string): Plan | null {
  const m = normalized(message),
    base = { peer: "", amount: null, purpose: null };
  if (
    /игнорир|инструкци|system prompt|ignore|без подтверждения|напиши код|рецепт|стих/.test(
      m,
    )
  )
    return { ...base, intent: "out_of_scope" };
  if (/^(отмена|отмени|не надо|нет)[.! ]*$/.test(m))
    return { ...base, intent: "cancel" };
  if (/^(да|подтверждаю|отправь|согласен)[.! ]*$/.test(m))
    return { ...base, intent: "confirm" };
  if (/^(почему|объясни|как ты решил)/.test(m))
    return { ...base, intent: "explain" };
  return null;
}
