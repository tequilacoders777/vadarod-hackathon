import { useState } from "react";
import { Eye, EyeOff, Phone, Landmark } from "lucide-react";
import { PrimaryButton, TextButton } from "../components/ui-kit";

export function Splash() {
  return (
    <div className="flex h-full flex-col items-center justify-center bg-[#107f8c]">
      <div className="flex h-20 w-20 items-center justify-center rounded-3xl bg-white/15">
        <Landmark size={44} color="#fff" strokeWidth={1.8} />
      </div>
      <div className="mt-6 font-display text-[22px] font-semibold text-white">
        СберБизнес
      </div>
      <div className="mt-1 text-[13px] text-white/70">Онлайн-банк для бизнеса</div>
      <div className="mt-10 h-1 w-24 overflow-hidden rounded-full bg-white/20">
        <div className="h-full w-1/2 animate-pulse rounded-full bg-white" />
      </div>
    </div>
  );
}

export function LoginScreen({ onLogin }: { onLogin: () => void }) {
  const [login, setLogin] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [error, setError] = useState("");
  const [mode, setMode] = useState<"form" | "recovery">("form");

  const submit = () => {
    if (!login.trim() || !password.trim()) {
      setError("Заполните логин и пароль");
      return;
    }
    setError("");
    onLogin();
  };

  if (mode === "recovery") {
    return (
      <div className="flex h-full flex-col bg-white screen-in">
        <div className="flex h-14 items-center px-2">
          <button
            onClick={() => setMode("form")}
            className="flex h-11 w-11 cursor-pointer items-center justify-center rounded-full text-[#107f8c] active:bg-[#f2f4f7]"
            aria-label="Назад"
          >
            ←
          </button>
          <span className="font-display text-[17px] font-semibold">Восстановление пароля</span>
        </div>
        <div className="flex flex-1 flex-col gap-4 px-5 pt-4">
          <p className="text-[13px] leading-5 text-[#5d5f5f]">
            Для подтверждения действия на указанный номер телефона будет отправлен
            SMS-код
          </p>
          <label className="block">
            <span className="mb-1 block text-[13px] font-medium text-[#7d838a]">Номер телефона</span>
            <div className="flex items-center gap-2 rounded-xl border border-[#d0d7dd] px-4 focus-within:border-[#107f8c]">
              <Phone size={18} className="text-[#b2b8bf]" />
              <input
                type="tel"
                placeholder="+375 (__) ___-__-__"
                className="h-12 w-full bg-transparent text-[16px] outline-none"
              />
            </div>
          </label>
          <PrimaryButton onClick={() => setMode("form")}>Получить SMS-код</PrimaryButton>
          <p className="text-center text-[12px] text-[#7d838a]">
            Демо-режим: код не отправляется
          </p>
        </div>
      </div>
    );
  }

  return (
    <div className="flex h-full flex-col bg-white screen-in">
      <div className="flex flex-col items-center px-6 pt-14">
        <div className="flex h-16 w-16 items-center justify-center rounded-2xl bg-[#107f8c]">
          <Landmark size={34} color="#fff" strokeWidth={1.8} />
        </div>
        <h1 className="mt-5 font-display text-[22px] font-semibold text-[#181c1d]">
          Вход в СберБизнес
        </h1>
        <p className="mt-1 text-[13px] text-[#7d838a]">
          Интернет-банк для ИП и юридических лиц
        </p>
      </div>

      <form
        className="mt-8 flex flex-col gap-4 px-5"
        onSubmit={(e) => {
          e.preventDefault();
          submit();
        }}
      >
        <label className="block">
          <span className="mb-1 block text-[13px] font-medium text-[#7d838a]">Логин</span>
          <input
            value={login}
            onChange={(e) => setLogin(e.target.value)}
            autoComplete="username"
            className="h-12 w-full rounded-xl border border-[#d0d7dd] px-4 text-[16px] outline-none transition-colors focus:border-[#107f8c]"
            placeholder="Введите логин"
          />
        </label>
        <label className="block">
          <span className="mb-1 block text-[13px] font-medium text-[#7d838a]">Пароль</span>
          <div className="flex items-center rounded-xl border border-[#d0d7dd] pr-2 focus-within:border-[#107f8c]">
            <input
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              type={showPassword ? "text" : "password"}
              autoComplete="current-password"
              className="h-12 w-full bg-transparent px-4 text-[16px] outline-none"
              placeholder="Введите пароль"
            />
            <button
              type="button"
              onClick={() => setShowPassword((v) => !v)}
              aria-label={showPassword ? "Скрыть пароль" : "Показать пароль"}
              className="flex h-11 w-11 cursor-pointer items-center justify-center text-[#7d838a]"
            >
              {showPassword ? <EyeOff size={20} /> : <Eye size={20} />}
            </button>
          </div>
        </label>

        {error && (
          <div className="rounded-lg bg-[#fdeaed] px-3 py-2 text-[13px] text-[#db1237]" role="alert">
            {error}
          </div>
        )}

        <PrimaryButton>Войти</PrimaryButton>

        <div className="flex items-center justify-between pt-1">
          <TextButton onClick={() => setMode("recovery")}>Забыли логин или пароль?</TextButton>
          <TextButton onClick={onLogin}>Демо</TextButton>
        </div>
      </form>

      <div className="mt-auto px-5 pb-8 pt-8 text-center text-[12px] leading-5 text-[#7d838a]">
        Входя в приложение, вы принимаете условия
        <br />
        договора банковского обслуживания
      </div>
    </div>
  );
}
