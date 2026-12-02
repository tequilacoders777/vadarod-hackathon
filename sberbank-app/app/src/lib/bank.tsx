import { createContext, useContext, useState, type ReactNode } from "react";
import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import type { Account, Operation, DocItem } from "../data/mock";
import { readSnapshot } from "./snapshot";
import { publicSupabase } from "./public-config";
const projectUrl=import.meta.env.VITE_SUPABASE_URL||publicSupabase.url;
const publishableKey=import.meta.env.VITE_SUPABASE_ANON_KEY||publicSupabase.publishableKey;
export interface Profile {
  name: string;
  unp: string | null;
  phone: string | null;
  holder?: string;
  manager?: string;
}
export interface Snapshot {
  catalog: typeof import("../data/mock");
  profile?: Profile | null;
  accounts: Account[];
  operations: Operation[];
  documents: DocItem[];
  simulation: true;
  pending?: Draft | null;
}
export interface Draft {
  id: string;
  recipient: string;
  account: string;
  bank: string;
  amount: number;
  currency: string;
  purpose: string;
  expires_at: string;
  source_account?: string;
  source_iban?: string;
}
export interface BankReply {
  status: string;
  reply: string;
  draft?: Draft;
  forecast?: {
    balance: number;
    planned_out: number;
    new_payment: number;
    end: number;
    until: string;
    assumptions: string[];
  };
  snapshot?: Snapshot;
  explanation?: unknown;
  events?: unknown[];
}
let client: SupabaseClient | undefined;
export function backendConfigured() {
  return !!(
    projectUrl && publishableKey
  );
}
function getClient() {
  if (!backendConfigured())
    throw new Error(
      "Backend ещё не подключён. Настройте Supabase для этой версии приложения.",
    );
  return (client ??= createClient(
    projectUrl,
    publishableKey,
  ));
}
async function request(
  action: string,
  data: Record<string, unknown> = {},
): Promise<BankReply & Partial<Snapshot>> {
  const sb = getClient();
  const { data: { session }, error: sessionError } = await sb.auth.getSession();
  if (sessionError) throw new Error("Не удалось восстановить демо-сеанс. Повторите вход.");
  if (!session) {
    const { error } = await sb.auth.signInAnonymously();
    if (error) throw new Error("Не удалось открыть демо-сеанс. Повторите попытку.");
  }
  const { data: result, error } = await sb.functions.invoke("finpilot", {
    body: { action, ...data },
  });
  if (error || result?.error) {
    throw new Error(result?.reply || "Не удалось получить ответ сервера. Проверьте соединение и повторите попытку.");
  }
  if (!result || typeof result !== "object") {
    throw new Error("Сервер вернул неполный ответ. Повторите подключение.");
  }
  return result;
}
interface BankState {
  snapshot: Snapshot | null;
  pending: Draft | null;
  isInitialized: boolean;
  isLoading: boolean;
  error: string | null;
  setPending: (draft: Draft | null) => void;
  connect: () => Promise<void>;
  refresh: () => Promise<void>;
  chat: (message: string) => Promise<BankReply>;
  decide: (id: string, action: "approve" | "cancel") => Promise<BankReply>;
  audit: () => Promise<unknown[]>;
}
const Context = createContext<BankState | null>(null);
export function BankProvider({ children }: { children: ReactNode }) {
  const [snapshot, setSnapshot] = useState<Snapshot | null>(null),
    [pending, setPending] = useState<Draft | null>(null),
    [isInitialized, setIsInitialized] = useState(false),
    [isLoading, setIsLoading] = useState(false),
    [error, setError] = useState<string | null>(null);

  const apply = (reply: BankReply & Partial<Snapshot>) => {
    if (reply.snapshot) setSnapshot(readSnapshot(reply.snapshot));
    return reply;
  };

  const refresh = async () => {
    setIsLoading(true);
    setError(null);
    try {
      const data = await request("dashboard");
      const next = readSnapshot(data);
      setSnapshot(next);
      setPending(next.pending || null);
      setIsInitialized(true);
    } catch (e) {
      const errorMsg = e instanceof Error ? e.message : "Не удалось подключиться";
      setError(errorMsg);
      throw e;
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <Context.Provider
      value={{
        snapshot,
        pending,
        isInitialized,
        isLoading,
        error,
        setPending,
        connect: refresh,
        refresh,
        chat: async (message) => {
          const r = apply(await request("chat", { message }));
          if (r.draft) setPending(r.draft);
          if (r.status === "cancelled") setPending(null);
          return r;
        },
        decide: async (id, decision) => {
          const r = apply(
            await request("decision", { draft_id: id, decision }),
          );
          setPending(null);
          return r;
        },
        audit: async () => (await request("audit")).events || [],
      }}
    >
      {children}
    </Context.Provider>
  );
}
export function useBank() {
  const ctx = useContext(Context);
  if (!ctx) throw new Error("BankProvider required");
  return ctx;
}
export function useSnapshot() {
  const { snapshot, isInitialized } = useBank();
  if (!isInitialized) {
    throw new Error("Bank session is initializing... Please wait.");
  }
  if (!snapshot) throw new Error("Bank session is not initialized");
  return snapshot;
}
