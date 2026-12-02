import { planSchema } from "./policy.ts";
export const defaultModel = "openai/gpt-4.1-mini";
export async function classify(
  messages: { role: string; content: string }[],
  env: (name: string) => string | undefined,
  fetcher: typeof fetch = fetch,
): Promise<unknown> {
  const key = env("OPENROUTER_API_KEY");
  if (!key) throw new Error("MODEL_NOT_CONFIGURED");
  const r = await fetcher("https://openrouter.ai/api/v1/chat/completions", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${key}`,
      "Content-Type": "application/json",
    },
    signal: AbortSignal.timeout(45000),
    body: JSON.stringify({
      model: env("OPENROUTER_MODEL") || defaultModel,
      messages,
      temperature: 0,
      max_tokens: 400,
      stream: false,
      provider: { require_parameters: true, data_collection: "deny" },
      response_format: {
        type: "json_schema",
        json_schema: { name: "bank_request", strict: true, schema: planSchema },
      },
    }),
  });
  if (!r.ok)
    throw new Error(
      r.status === 401
        ? "MODEL_AUTH_FAILED"
        : r.status === 402
          ? "MODEL_CREDIT_LIMIT"
          : r.status === 429
            ? "MODEL_RATE_LIMIT"
            : "MODEL_UNAVAILABLE",
    );
  const data = await r.json();
  if (data.error) throw new Error("MODEL_UNAVAILABLE");
  const msg = data.choices?.[0]?.message;
  if (
    typeof msg?.content !== "string" ||
    data.choices?.[0]?.finish_reason === "length"
  )
    throw new Error("INVALID_MODEL_PLAN");
  try {
    return JSON.parse(msg.content);
  } catch {
    throw new Error("INVALID_MODEL_PLAN");
  }
}
