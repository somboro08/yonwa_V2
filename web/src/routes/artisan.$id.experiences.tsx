import { useEffect, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowLeft01Icon, TicketsIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { loadArtisanExperiences } from "@/lib/yonwa/supabase";
import type { Experience } from "@/lib/yonwa/types";
import { ExperienceCard } from "@/components/experience-card";
import { ExperienceGridSkeleton } from "@/components/skeleton";

export const Route = createFileRoute("/artisan/$id/experiences")({ component: ArtisanExperiencesPage });
function ArtisanExperiencesPage() { const { id } = Route.useParams(); const [items, setItems] = useState<Experience[]>([]); const [loading, setLoading] = useState(true); useEffect(() => { let alive = true; setLoading(true); void loadArtisanExperiences(id).then((next) => { if (alive) setItems(next); }).finally(() => { if (alive) setLoading(false); }); return () => { alive = false; }; }, [id]); return <div className="px-4 pt-6 md:px-8"><div className="mx-auto max-w-4xl"><Link to="/artisan/$id" params={{ id }} className="inline-flex items-center gap-2 text-sm text-muted"><Hi icon={ArrowLeft01Icon} size={16} />Profil artisan</Link><div className="mt-5 flex items-center gap-3"><span className="inline-flex size-11 items-center justify-center rounded-full bg-primary/10 text-primary"><Hi icon={TicketsIcon} size={20} /></span><div><h1 className="font-display text-3xl">Expériences publiées</h1><p className="text-sm text-muted">Le catalogue proposé par cet artisan.</p></div></div>{loading ? <div className="mt-8"><ExperienceGridSkeleton count={3} /></div> : items.length === 0 ? <p className="mt-8 rounded-3xl bg-surface p-8 text-center text-sm text-muted">Aucune expérience publiée.</p> : <div className="mt-8 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">{items.map((item) => <ExperienceCard key={item.id} experience={item} />)}</div>}</div></div>; }
