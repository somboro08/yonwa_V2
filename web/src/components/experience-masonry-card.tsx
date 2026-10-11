import { Link } from "@tanstack/react-router";
import { Location01Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import type { Experience } from "@/lib/yonwa/types";
import { cn } from "@/lib/utils";

export function ExperienceMasonryCard({
  experience,
  className,
}: {
  experience: Experience;
  className?: string;
}) {
  return (
    <article
      className={cn(
        "group flex flex-col overflow-hidden rounded-[20px] border border-[#EAECEF] bg-white text-left shadow-[0_4px_18px_rgba(15,23,42,0.05)] transition-all duration-200 hover:-translate-y-1 hover:shadow-[0_10px_24px_rgba(15,23,42,0.09)] dark:border-white/10 dark:bg-[#111A2E]",
        className,
      )}
    >
      {/* 1. Grande image immersive en haut avec coins arrondis */}
      <div className="relative h-[145px] w-full overflow-hidden bg-slate-100 dark:bg-slate-800">
        <img
          src={experience.images[0]}
          alt={experience.title}
          className="size-full object-cover transition-transform duration-300 group-hover:scale-105"
        />
        {/* 2. Badge orange de lieu placé sur l'image */}
        <div className="absolute top-2.5 left-2.5 z-10 inline-flex items-center gap-1 rounded-full bg-[#EF8E0E] px-2.5 py-1 text-[10.5px] font-bold text-white shadow-[0_2px_8px_rgba(239,142,14,0.45)]">
          <Hi icon={Location01Icon} size={11} className="shrink-0" />
          <span>{experience.city}</span>
        </div>
      </div>

      {/* 3. Zone d'information blanche */}
      <div className="flex flex-1 flex-col p-3">
        {/* 4. Titre en noir, bold, lisible */}
        <h3 className="line-clamp-2 min-h-[36px] text-[13.5px] font-bold leading-tight text-[#0F172A] dark:text-white">
          {experience.title}
        </h3>

        {/* 5. Courte description en gris */}
        <p className="mt-1 line-clamp-2 min-h-[28px] text-[11px] leading-snug text-[#64748B] dark:text-slate-400">
          {experience.tagline || experience.description}
        </p>

        {/* 6. Trois badges de confiance visibles */}
        <div className="mt-2.5 flex flex-wrap gap-1">
          <span className="rounded-[5px] bg-[#FFEDD5] px-1.5 py-0.5 text-[9.5px] font-semibold text-[#C2410C]">
            Certifié
          </span>
          <span className="rounded-[5px] bg-[#DCFCE7] px-1.5 py-0.5 text-[9.5px] font-semibold text-[#15803D]">
            Sécurisé
          </span>
          <span className="rounded-[5px] bg-[#FEF9C3] px-1.5 py-0.5 text-[9.5px] font-semibold text-[#A16207]">
            Authentique
          </span>
        </div>

        {/* 7. Bouton orange pleine largeur avec coins arrondis et le texte « Réserver » */}
        <Link
          to="/experience/$id"
          params={{ id: experience.id }}
          className="mt-3 block w-full rounded-xl bg-[#EF8E0E] py-2 text-center text-[12.5px] font-bold text-white shadow-[0_3px_10px_rgba(239,142,14,0.25)] transition hover:bg-[#E07D05] active:translate-y-0"
        >
          Réserver
        </Link>
      </div>
    </article>
  );
}
