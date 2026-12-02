import { createContext, useContext, useState, type ReactNode } from "react";
import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import type { Account, Operation, DocItem } from "../data/mock";
import { publicSupabase } from "./public-config";
const projectUrl=import.meta.env.VITE_SUPABASE_URL||publicSupabase.url;
const publishableKey=import.meta.env.VITE_SUPABASE_ANON_KEY||publicSupabase.publishableKey;
export interface Profile {
  name: string;
  unp: string | null;
  phone: string | null;
}
export interface Snapshot {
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
  console.log('[Bank] Request:', { action, data, projectUrl, hasKey: !!publishableKey });
  
  const sb = getClient();
  
  try {
    console.log('[Bank] Getting session...');
    const {
      data: { session },
      error: sessionError,
    } = await sb.auth.getSession();
    
    if (sessionError) {
      console.error('[Bank] Session error:', sessionError);
      throw new Error("Ошибка сессии: " + sessionError.message);
    }
    
    console.log('[Bank] Session:', session ? 'exists' : 'null');
    
    if (!session) {
      console.log('[Bank] Signing in anonymously...');
      const { data: authData, error: authError } = await sb.auth.signInAnonymously();
      
      if (authError) {
        console.error('[Bank] Anonymous auth error:', authError);
        throw new Error(
          "Не удалось открыть демо-сеанс: " + authError.message,
        );
      }
      
      console.log('[Bank] Anonymous auth success:', authData?.user?.id);
    }
    
    console.log('[Bank] Calling Edge Function finpilot...');
    const { data: result, error: fnError } = await sb.functions.invoke("finpilot", {
      body: { action, ...data },
    });
    
    if (fnError) {
      console.error('[Bank] Edge Function error:', fnError);
      throw new Error(
        "Edge Function ошибка: " + fnError.message,
      );
    }
    
    if (result?.error) {
      console.error('[Bank] Result error:', result.error);
      throw new Error(
        result.reply || "Backend вернул ошибку: " + result.error,
      );
    }
    
    console.log('[Bank] Success:', result?.status);
    return result;
  } catch (e) {
    console.error('[Bank] Request failed:', e);
    throw e;
  }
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
    // Для apply_plan/decision: snapshot обёрнут в поле reply.snapshot
    if (reply.snapshot) {
      setSnapshot(reply.snapshot);
    }
    // Для dashboard: RPC возвращает snapshot как корневой объект (accounts, profile...)
    else if ((reply as Partial<Snapshot>).accounts) {
      setSnapshot(reply as unknown as Snapshot);
    }
    return reply;
  };

  const refresh = async () => {
    setIsLoading(true);
    setError(null);
    try {
      const data = await request("dashboard");
      apply(data);
      setPending((data as Partial<Snapshot>).pending || null);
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
