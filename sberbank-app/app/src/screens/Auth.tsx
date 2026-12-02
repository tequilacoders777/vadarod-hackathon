import { Landmark } from "lucide-react";
import { PrimaryButton } from "../components/ui-kit";

export function Splash() {
  return (
    <div className="flex h-full flex-col items-center justify-center bg-[#107f8c]">
      <div className="flex h-20 w-20 items-center justify-center rounded-3xl bg-white/15">
        <Landmark size={44} color="#fff" strokeWidth={1.8} />
      </div>
      <div className="mt-6 font-display text-[22px] font-semibold text-white">
        СберБизнес
      </div>
      <div className="mt-1 text-[13px] text-white/70">
        Онлайн-банк для бизнеса
      </div>
      <div className="mt-10 h-1 w-24 overflow-hidden rounded-full bg-white/20">
        <div className="h-full w-1/2 animate-pulse rounded-full bg-white" />
      </div>
    </div>
  );
}

export function LoginScreen({
  onLogin,
  connecting,
  error,
}: {
  onLogin: () => void;
  connecting: boolean;
  error: string;
}) {
  return (
    <div className="flex min-h-dvh flex-col bg-white screen-in">
      <div className="flex flex-col items-center px-6 pt-14">
        <div className="flex h-16 w-16 items-center justify-center rounded-2xl bg-[#107f8c]">
          <Landmark size={34} color="#fff" strokeWidth={1.8} />
        </div>
        <h1 className="mt-5 font-display text-[22px] font-semibold text-[#181c1d]">
          СберБизнес · FinPilot
        </h1>
        <p className="mt-2 text-center text-[14px] text-[#7d838a]">
          Учебная среда для жюри
        </p>
      </div>
      <div className="mt-8 flex flex-col gap-4 px-5">
        <p className="text-[16px] leading-6 text-[#5d5f5f]">
          Личный демо-счёт, история операций и ИИ-помощник. Все данные
          вымышлены, реальные переводы не выполняются.
        </p>
        {error && (
          <p
            role="alert"
            className="rounded-xl bg-[#fdeaed] p-3 text-[14px] text-[#db1237]"
          >
            {error}
          </p>
        )}
        <PrimaryButton disabled={connecting} onClick={onLogin}>
          {connecting ? "Подключение…" : "Открыть демо-счёт"}
        </PrimaryButton>
        <p className="text-[14px] text-[#7d838a]">
          Банковский логин и пароль не требуются.
        </p>
      </div>
    </div>
  );
}
