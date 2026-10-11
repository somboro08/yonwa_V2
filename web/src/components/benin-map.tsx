import { Link } from "@tanstack/react-router";
import type { Experience } from "@/lib/yonwa/types";
import { cn } from "@/lib/utils";

const PINS: { city: string; x: number; y: number }[] = [
  { city: "Ouidah", x: 28, y: 78 },
  { city: "Cotonou", x: 48, y: 82 },
  { city: "Ganvié", x: 46, y: 68 },
  { city: "Porto-Novo", x: 68, y: 80 },
  { city: "Abomey", x: 32, y: 42 },
];

export function BeninMap({
  experiences,
  activeCity,
  onCity,
}: {
  experiences: Experience[];
  activeCity?: string | null;
  onCity?: (city: string) => void;
}) {
  const counts = Object.fromEntries(
    PINS.map((p) => [
      p.city,
      experiences.filter((e) => e.city === p.city).length,
    ]),
  );

  return (
    <div className="relative overflow-hidden rounded-[28px] bg-navy p-4 text-white shadow-[var(--shadow-border)]">
      <p className="px-2 pt-1 text-[11px] font-medium tracking-[0.18em] text-white/50 uppercase">
        Carte du Sud
      </p>
      <svg viewBox="0 0 100 100" className="mx-auto mt-1 h-[280px] w-full max-w-sm">
        <path
          d="M38 8 L52 8 L58 18 L62 34 L70 48 L78 62 L86 78 L82 92 L18 92 L14 78 L22 58 L26 40 L32 22 Z"
          fill="rgba(243,245,249,0.06)"
          stroke="rgba(243,245,249,0.22)"
          strokeWidth="0.8"
        />
        <path
          d="M18 88 C34 84, 62 86, 82 88"
          fill="none"
          stroke="rgba(239,142,14,0.55)"
          strokeWidth="1.2"
        />
        {PINS.map((p) => {
          const active = activeCity === p.city;
          return (
            <g
              key={p.city}
              className="cursor-pointer"
              onClick={() => onCity?.(p.city)}
            >
              <circle
                cx={p.x}
                cy={p.y}
                r={active ? 4.6 : 3.2}
                fill={active ? "#ef8e0e" : "#f3f5f9"}
              />
              <circle
                cx={p.x}
                cy={p.y}
                r={active ? 8 : 6}
                fill="none"
                stroke={active ? "#ef8e0e" : "rgba(243,245,249,0.35)"}
                strokeWidth="0.6"
              />
              <text
                x={p.x + 6}
                y={p.y + 1.4}
                fontSize="4.2"
                fill="#f3f5f9"
                fontFamily="Jost, sans-serif"
              >
                {p.city}
              </text>
            </g>
          );
        })}
      </svg>
      <div className="mt-1 flex flex-wrap gap-2 px-1 pb-1">
        {PINS.map((p) => (
          <button
            key={p.city}
            type="button"
            onClick={() => onCity?.(p.city)}
            className={cn(
              "rounded-full px-3 py-1 text-xs font-medium",
              activeCity === p.city
                ? "bg-primary text-primary-fg"
                : "bg-white/8 text-white/80",
            )}
          >
            {p.city}
            <span className="ml-1 tabular-nums opacity-70">{counts[p.city]}</span>
          </button>
        ))}
      </div>
      {activeCity ? (
        <div className="mt-2 space-y-1 px-1">
          {experiences
            .filter((e) => e.city === activeCity)
            .slice(0, 3)
            .map((e) => (
              <Link
                key={e.id}
                to="/experience/$id"
                params={{ id: e.id }}
                className="block rounded-xl px-3 py-2 text-sm text-white/90 hover:bg-white/6"
              >
                {e.title}
              </Link>
            ))}
        </div>
      ) : null}
    </div>
  );
}
