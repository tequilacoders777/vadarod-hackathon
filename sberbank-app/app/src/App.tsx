import { BankProvider, useBank } from "./lib/bank";
import { useEffect, useState } from "react";
import { BottomNav, type TabId } from "./components/BottomNav";
import { Splash, LoginScreen } from "./screens/Auth";
import { MainScreen } from "./screens/Main";
import { DocumentsScreen, CreateScreen, ProductsScreen } from "./screens/Tabs";
import { AgentScreen } from "./screens/Agent";
import { MoreScreen } from "./screens/More";
import {
  AccountScreen,
  StatementScreen,
  PaymentScreen,
  EripScreen,
  ChatScreen,
  NotificationsScreen,
  ContactsScreen,
  RatesScreen,
  RestrictionsScreen,
  ProfileScreen,
  SettingsScreen,
} from "./screens/Sub";
import type { Screen } from "./types";

type Phase = "splash" | "auth" | "app";

const tabOf = (s: Screen): TabId =>
  s.name === "docs"
    ? "docs"
    : s.name === "create" || s.name === "payment" || s.name === "erip"
      ? "create"
      : s.name === "products"
        ? "products"
        : s.name === "agent"
          ? "agent"
          : "main";

export default function App() {
  return (
    <BankProvider>
      <Application />
    </BankProvider>
  );
}

function Application() {
  const bank = useBank();
  const [connecting, setConnecting] = useState(false);
  const [connectionError, setConnectionError] = useState("");
  const login = async () => {
    setConnecting(true);
    setConnectionError("");
    try {
      await bank.connect();
      setPhase("app");
    } catch (e) {
      const msg = e instanceof Error ? e.message : "Не удалось подключиться.";
      setConnectionError(msg);
    } finally {
      setConnecting(false);
    }
  };
  const [phase, setPhase] = useState<Phase>("splash");
  const [screen, setScreen] = useState<Screen>({ name: "main" });
  const [history, setHistory] = useState<Screen[]>([]);

  useEffect(() => {
    const t = setTimeout(() => setPhase("auth"), 1200);
    return () => clearTimeout(t);
  }, []);

  const go = (s: Screen) => {
    setHistory((h) => [...h, screen]);
    setScreen(s);
    window.scrollTo(0, 0);
  };

  const goTab = (t: TabId) => {
    setHistory([]);
    setScreen({ name: t } as Screen);
  };

  const back = () => {
    setHistory((h) => {
      const prev = h[h.length - 1];
      if (prev) setScreen(prev);
      return h.slice(0, -1);
    });
  };

  const logout = () => {
    setPhase("auth");
    setScreen({ name: "main" });
    setHistory([]);
  };

  const renderScreen = (s: Screen) => {
    switch (s.name) {
      case "main":
        return <MainScreen go={go} />;
      case "docs":
        return <DocumentsScreen go={go} />;
      case "create":
        return <CreateScreen go={go} />;
      case "products":
        return <ProductsScreen go={go} />;
      case "agent":
        return <AgentScreen />;
      case "more":
        return <MoreScreen go={go} onLogout={logout} />;
      case "account":
        return <AccountScreen id={s.id} go={history.length ? back : go} />;
      case "statement":
        return <StatementScreen go={history.length ? back : go} />;
      case "payment":
        return <PaymentScreen go={go} />;
      case "erip":
        return <EripScreen go={go} />;
      case "chat":
        return <ChatScreen go={history.length ? back : go} />;
      case "notifications":
        return <NotificationsScreen go={history.length ? back : go} />;
      case "contacts":
        return <ContactsScreen go={history.length ? back : go} />;
      case "rates":
        return <RatesScreen go={history.length ? back : go} />;
      case "restrictions":
        return <RestrictionsScreen go={history.length ? back : go} />;
      case "profile":
        return <ProfileScreen go={history.length ? back : go} />;
      case "settings":
        return <SettingsScreen go={history.length ? back : go} />;
    }
  };

  // Loading state during connection
  if (bank.isLoading && !bank.snapshot) {
    return (
      <div className="mx-auto flex min-h-dvh max-w-[430px] flex-col items-center justify-center bg-white px-6 text-center">
        <div className="mb-4 h-12 w-12 animate-spin rounded-full border-4 border-[#107f8c] border-t-transparent" />
        <h2 className="mb-2 font-display text-[18px] font-semibold text-[#181c1d]">
          Подключение к банку...
        </h2>
        <p className="text-[14px] text-[#7d838a]">
          Открываем демо-счёт
        </p>
      </div>
    );
  }

  // Error state
  if (connectionError || (!bank.snapshot && bank.error)) {
    return (
      <div className="mx-auto flex min-h-dvh max-w-[430px] flex-col items-center justify-center bg-white px-6 text-center">
        <div className="mb-4 flex h-16 w-16 items-center justify-center rounded-full bg-[#fdeaed]">
          <svg className="h-8 w-8 text-[#db1237]" fill="none" viewBox="0 0 24 24" stroke="currentColor">
            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z" />
          </svg>
        </div>
        <h2 className="mb-2 font-display text-[18px] font-semibold text-[#181c1d]">
          Не удалось подключиться
        </h2>
        <p className="mb-4 text-[14px] text-[#7d838a]">
          Проверьте подключение и настройки сервера
        </p>
        <p className="mb-6 max-w-xs rounded-xl bg-[#fdeaed] p-3 text-[13px] text-[#db1237]">
          {connectionError || bank.error}
        </p>
        <button
          onClick={async () => {
            setConnectionError("");
            await login();
          }}
          className="rounded-xl bg-[#107f8c] px-6 py-3 text-[14px] font-medium text-white transition-colors hover:bg-[#0d6670]"
        >
          Попробовать снова
        </button>
      </div>
    );
  }

  return (
    <div className="mx-auto flex min-h-dvh max-w-[430px] flex-col bg-white shadow-[0_0_40px_rgba(24,28,29,0.08)]">
      {phase === "splash" && (
        <div className="fixed inset-0 z-20 mx-auto max-w-[430px]">
          <Splash />
        </div>
      )}
      {(phase === "auth" || (phase === "app" && !bank.snapshot)) && (
        <div className="flex min-h-dvh flex-col">
          <LoginScreen
            onLogin={login}
            connecting={connecting}
            error={connectionError}
          />
        </div>
      )}
      {phase === "app" && bank.isInitialized && bank.snapshot && (
        <div className="flex h-dvh flex-col">
          <div className="min-h-0 flex-1">{renderScreen(screen)}</div>
          <BottomNav active={tabOf(screen)} onChange={goTab} />
        </div>
      )}
    </div>
  );
}
