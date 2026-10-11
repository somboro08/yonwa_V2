import type { LucideIcon } from "lucide-react";
import { cn } from "@/lib/utils";

type IconWellProps = {
  icon: LucideIcon;
  size?: number;
  className?: string;
  iconClassName?: string;
  tone?: "plain" | "accent" | "ink" | "soft";
};

const toneClass: Record<NonNullable<IconWellProps["tone"]>, string> = {
  plain:
    "border-border bg-surface text-fg shadow-[var(--shadow-border)]",
  accent: "border-transparent bg-primary text-primary-fg",
  ink: "border-transparent bg-fg text-bg",
  soft: "border-border bg-raised text-muted",
};

export function IconWell({
  icon: Icon,
  size = 20,
  className,
  iconClassName,
  tone = "plain",
}: IconWellProps) {
  return (
    <span
      className={cn(
        "inline-flex size-11 shrink-0 items-center justify-center rounded-full",
        toneClass[tone],
        className,
      )}
    >
      <Icon
        size={size}
        strokeWidth={1.6}
        className={iconClassName}
      />
    </span>
  );
}

export function Hi({
  icon: Icon,
  size = 20,
  className,
}: {
  icon: LucideIcon;
  size?: number;
  className?: string;
}) {
  return (
    <Icon
      size={size}
      strokeWidth={1.6}
      className={className}
    />
  );
}

