import { useEffect, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowLeft01Icon, Notification01Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { Button } from "@/components/ui/button";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { ListRowsSkeleton } from "@/components/skeleton";
import { loadNotifications, markNotificationRead } from "@/lib/yonwa/supabase";
import type { Notification } from "@/lib/yonwa/types";

export const Route = createFileRoute("/notifications")({ component: NotificationsPage });

function NotificationsPage() {
  const user = useYonwa((state: YonwaState) => state.user);
  const setAuth = useYonwa((state: YonwaState) => state.setAuthOpen);
  const [items, setItems] = useState<Notification[]>([]);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (!user) return;
    let alive = true;
    setLoading(true);
    void loadNotifications(user.id)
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

  if (!user) return <div className="mx-auto max-w-sm px-6 py-20 text-center"><Hi icon={Notification01Icon} size={36} /><h1 className="mt-4 font-display text-2xl">Tes notifications</h1><p className="mt-2 text-sm text-muted">Connecte-toi pour retrouver tes alertes Yonwa.</p><Button className="mt-6" onClick={() => setAuth(true)}>Se connecter</Button></div>;
  const currentUser = user;

  async function read(item: Notification) {
    if (item.read) return;
    setItems((current) => current.map((entry) => entry.id === item.id ? { ...entry, read: true } : entry));
    await markNotificationRead(currentUser.id, item.id);
  }

  return (
    <div className="px-4 pt-6 md:px-8">
      <div className="mx-auto max-w-2xl">
        <Link to="/" className="inline-flex items-center gap-2 text-sm text-muted"><Hi icon={ArrowLeft01Icon} size={16} /> Accueil</Link>
        <div className="mt-5 flex items-center gap-3"><span className="inline-flex size-11 items-center justify-center rounded-full bg-primary/10 text-primary"><Hi icon={Notification01Icon} size={20} /></span><div><h1 className="font-display text-3xl">Notifications</h1><p className="text-sm text-muted">Les nouvelles de tes expériences.</p></div></div>
        {loading ? <div className="mt-6"><ListRowsSkeleton count={4} /></div> : items.length === 0 ? <div className="mt-8 rounded-3xl bg-surface p-8 text-center shadow-[var(--shadow-border)]"><Hi icon={Notification01Icon} size={30} /><p className="mt-3 text-sm text-muted">Tu n'as pas encore de notification.</p></div> : <div className="mt-6 space-y-2">{items.map((item) => <button key={item.id} type="button" onClick={() => { void read(item); if (item.actionUrl) window.location.href = item.actionUrl; }} className={`flex w-full gap-3 rounded-2xl p-4 text-left shadow-[var(--shadow-border)] ${item.read ? "bg-surface" : "bg-primary/10"}`}><span className="mt-1 inline-flex size-2 shrink-0 rounded-full bg-primary" /><span className="min-w-0 flex-1"><span className="block font-medium">{item.title}</span><span className="mt-1 block text-sm text-muted">{item.body}</span><span className="mt-2 block text-xs text-faint">{new Date(item.createdAt).toLocaleString("fr-FR")}</span></span></button>)}</div>}
      </div>
    </div>
  );
}
