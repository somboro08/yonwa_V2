import type { ReactNode } from "react";
import { cn } from "@/lib/utils";
import type { Category } from "@/lib/yonwa/types";
import { CATEGORY_META } from "@/lib/yonwa/types";

export function Badge({
  className,
  children,
}: {
  className?: string;
  children: ReactNode;
}) {
  return (
    <span
      className={cn(
        "inline-flex items-center gap-1 rounded-full px-2.5 py-1 text-[11px] font-medium tracking-wide",
        className,
      )}
    >
      {children}
    </span>
  );
}

const catBg: Record<Category, string> = {
  danse: "bg-cat-danse text-white",
  gastronomie: "bg-cat-gastro text-navy",
  sculpture: "bg-cat-craft text-navy",
  artisanat: "bg-cat-craft text-navy",
  culture: "bg-cat-culture text-white",
};

export function CategoryBadge({
  category,
  city,
}: {
  category: Category;
  city?: string;
}) {
  const meta = CATEGORY_META[category] ?? { label: category, token: "cat-culture" as const };
  return (
    <Badge className={catBg[category] ?? "bg-raised text-fg"}>
      {city ?? meta.label}
    </Badge>
  );
}
