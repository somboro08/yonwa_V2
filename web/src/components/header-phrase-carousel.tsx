import { useEffect, useState } from "react";
import { cn } from "@/lib/utils";

/**
 * Carrousel vertical des phrases du hero, affiché au centre de la
 * première ligne du header. Chaque phrase glisse depuis le bas en fondu,
 * avec la miniature du visuel correspondant.
 */
const PHRASES = [
  {
    img: "/yonwa-background-sculptural-thumb.webp",
    eyebrow: "Yonwa · Bénin",
    text: "Le Bénin se raconte en gestes",
  },
  {
    img: "/yonwa-background-golden-coast-thumb.webp",
    eyebrow: "Artisans · Culture · Bénin",
    text: "Des gestes qui traversent les âges",
  },
  {
    img: "/yonwa-background-abstract-forms-thumb.webp",
    eyebrow: "Réserver · Partager · Transmettre",
    text: "Le meilleur du Bénin à vivre",
  },
] as const;

export function HeaderPhraseCarousel({ overlay }: { overlay: boolean }) {
  const [index, setIndex] = useState(0);
  const [paused, setPaused] = useState(false);

  useEffect(() => {
    if (paused) return;
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const timer = window.setInterval(() => {
      setIndex((current) => (current + 1) % PHRASES.length);
    }, 4000);
    return () => window.clearInterval(timer);
  }, [paused]);

  const item = PHRASES[index % PHRASES.length] ?? PHRASES[0];

  return (
    <div
      className="flex h-10 max-w-xs items-center gap-2.5"
      aria-live="polite"
      onMouseEnter={() => setPaused(true)}
      onMouseLeave={() => setPaused(false)}
    >
      <img
        key={item.img}
        src={item.img}
        alt=""
        aria-hidden
        className="phrase-in size-7 shrink-0 rounded-full object-cover"
      />
      <div key={item.text} className="phrase-in min-w-0">
        <p
          className={cn(
            "text-[9px] font-semibold tracking-[0.22em] uppercase",
            overlay ? "text-white/70" : "text-muted",
          )}
        >
          {item.eyebrow}
        </p>
        <p
          className={cn(
            "truncate text-[13px] font-semibold",
            overlay ? "text-white" : "text-fg",
          )}
        >
          {item.text}
        </p>
      </div>
    </div>
  );
}
