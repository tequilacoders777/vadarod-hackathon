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
      setConnectionError(
        e instanceof Error ? e.message : "Не удалось подключиться.",
      );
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

  return (
    <div className="mx-auto flex min-h-dvh max-w-[430px] flex-col bg-white shadow-[0_0_40px_rgba(24,28,29,0.08)]">
      {phase === "splash" && (
        <div className="fixed inset-0 z-20 mx-auto max-w-[430px]">
          <Splash />
        </div>
      )}
      {phase === "auth" && (
        <div className="flex min-h-dvh flex-col">
          <LoginScreen
            onLogin={login}
            connecting={connecting}
            error={connectionError}
          />
        </div>
      )}
      {phase === "app" && (
        <div className="flex h-dvh flex-col">
          <div className="min-h-0 flex-1">{renderScreen(screen)}</div>
          <BottomNav active={tabOf(screen)} onChange={goTab} />
        </div>
      )}
    </div>
  );
}
