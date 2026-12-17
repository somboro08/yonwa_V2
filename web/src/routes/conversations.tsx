import { useEffect, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { AiChat01Icon, ArrowLeft01Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { loadConversations } from "@/lib/yonwa/supabase";
import type { Conversation } from "@/lib/yonwa/types";
import { Button } from "@/components/ui/button";
import { ListRowsSkeleton } from "@/components/skeleton";

export const Route = createFileRoute("/conversations")({ component: ConversationsPage });
function ConversationsPage() {
  const user = useYonwa((state: YonwaState) => state.user);
  const setAuth = useYonwa((state: YonwaState) => state.setAuthOpen);
  const [items, setItems] = useState<Conversation[]>([]);
  const [loading, setLoading] = useState(false);
  useEffect(() => {
    if (!user) return;
    let alive = true;
    setLoading(true);
    void loadConversations(user.id)
      .then((next) => {
        if (alive) setItems(next);
      })
      .finally(() => {
        if (alive) setLoading(false);
      });
    return () => {
      alive = false;
    };
  }, [user]);
  if (!user) return <div className="mx-auto max-w-sm px-6 py-20 text-center"><Hi icon={AiChat01Icon} size={36} /><h1 className="mt-4 font-display text-2xl">Tes messages</h1><p className="mt-2 text-sm text-muted">Connecte-toi pour échanger avec les artisans.</p><Button className="mt-6" onClick={() => setAuth(true)}>Se connecter</Button></div>;
  return <div className="px-4 pt-6 md:px-8"><div className="mx-auto max-w-2xl"><Link to="/" className="inline-flex items-center gap-2 text-sm text-muted"><Hi icon={ArrowLeft01Icon} size={16} />Accueil</Link><h1 className="mt-5 font-display text-3xl">Messages</h1>{loading ? <div className="mt-6"><ListRowsSkeleton count={4} variant="row" /></div> : items.length === 0 ? <div className="mt-8 rounded-3xl bg-surface p-8 text-center shadow-[var(--shadow-border)]"><Hi icon={AiChat01Icon} size={32} /><p className="mt-3 text-sm text-muted">Les conversations liées à tes réservations apparaîtront ici.</p></div> : <div className="mt-6 divide-y divide-border rounded-3xl bg-surface px-4 shadow-[var(--shadow-border)]">{items.map((item) => <Link key={item.id} to="/conversation/$id" params={{ id: item.id }} preload="intent" className="flex gap-3 py-4"><span className="inline-flex size-11 shrink-0 items-center justify-center rounded-full bg-primary/10 font-semibold text-primary">{(item.participantTwoName ?? "A").slice(0, 1).toUpperCase()}</span><span className="min-w-0 flex-1"><span className="block font-medium">{item.participantTwoName ?? "Artisan"}</span><span className="block truncate text-sm text-muted">{item.lastMessage ?? item.experienceTitle}</span><span className="block text-xs text-faint">{item.experienceTitle}</span></span></Link>)}</div>}</div></div>;
}
