import type { ReactNode } from "react";
import { ChevronLeft } from "lucide-react";

export function PageHeader({
  title,
  onBack,
  right,
}: {
  title: string;
  onBack?: () => void;
  right?: ReactNode;
}) {
  return (
    <header className="sticky top-0 z-10 flex h-14 shrink-0 items-center gap-2 border-b border-[#e4e8eb] bg-white px-2">
      {onBack && (
        <button
          onClick={onBack}
          aria-label="Назад"
          className="flex h-11 w-11 cursor-pointer items-center justify-center rounded-full text-[#107f8c] transition-colors active:bg-[#f2f4f7] focus-visible:outline-2 focus-visible:outline-[#107f8c]"
        >
          <ChevronLeft size={26} />
        </button>
      )}
      <h1 className="font-display flex-1 truncate text-[17px] font-semibold text-[#181c1d]">
        {title}
      </h1>
      {right}
    </header>
  );
}

export function StatusBadge({ status }: { status: string }) {
  const map: Record<string, string> = {
    "Исполнен": "bg-[#e3f4f0] text-[#0e7a6f]",
    "На подпись": "bg-[#fdf0e2] text-[#b06a00]",
    "В обработке": "bg-[#e8f0fa] text-[#2563a8]",
    "Отклонён": "bg-[#fdeaed] text-[#db1237]",
    "Черновик": "bg-[#f2f4f7] text-[#7d838a]",
  };
  return (
    <span
      className={`inline-block rounded-md px-2 py-0.5 text-[11px] font-medium ${map[status] ?? map["Черновик"]}`}
    >
      {status}
    </span>
  );
}

export function PrimaryButton({
  children,
  onClick,
  disabled,
}: {
  children: ReactNode;
  onClick?: () => void;
  disabled?: boolean;
}) {
  return (
    <button
      onClick={onClick}
      disabled={disabled}
      className="h-12 w-full cursor-pointer rounded-xl bg-[#107f8c] text-[15px] font-semibold text-white transition-all duration-150 enabled:hover:bg-[#0d6e7a] enabled:active:scale-[0.98] disabled:cursor-not-allowed disabled:opacity-40 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#107f8c]"
    >
      {children}
    </button>
  );
}

export function TextButton({
  children,
  onClick,
}: {
  children: ReactNode;
  onClick?: () => void;
}) {
  return (
    <button
      onClick={onClick}
      className="cursor-pointer text-[14px] font-semibold text-[#107f8c] transition-colors hover:text-[#0d6e7a] active:opacity-70 focus-visible:outline-2 focus-visible:outline-[#107f8c]"
    >
      {children}
    </button>
  );
}
