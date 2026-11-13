import { useEffect, useRef, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowLeft01Icon, TicketsIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { Button } from "@/components/ui/button";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { loadScratchCards, revealScratchCard } from "@/lib/yonwa/supabase";
import type { ScratchCard } from "@/lib/yonwa/types";
import { toast } from "sonner";

export const Route = createFileRoute("/scratch-card")({ component: ScratchCardPage });

function ScratchCardPage() {
  const user = useYonwa((state: YonwaState) => state.user);
  const setAuth = useYonwa((state: YonwaState) => state.setAuthOpen);
  const [cards, setCards] = useState<ScratchCard[]>([]);
  const [revealingId, setRevealingId] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (!user) return;
    let alive = true;
    setLoading(true);
    void loadScratchCards(user.id)
      .then((next) => {
        if (alive) setCards(next);
      })
      .finally(() => {
        if (alive) setLoading(false);
      });
    return () => {
      alive = false;
    };
  }, [user]);

  if (!user) return <EmptyState title="Tes cartes surprises" body="Connecte-toi pour retrouver les cartes offertes par Yonwa." onClick={() => setAuth(true)} />;

  async function reveal(card: ScratchCard) {
    if (card.status !== "UNSCRATCHED" || revealingId) return;
    setRevealingId(card.id);
    try {
      const updated = await revealScratchCard(card.id);
      setCards((items) => items.map((item) => item.id === updated.id ? { ...item, ...updated } : item));
      toast.success("Ta récompense est révélée !");
    } catch (error) { toast.error(error instanceof Error ? error.message : "Carte impossible à révéler."); }
    finally { setRevealingId(null); }
  }

  return (
    <div className="px-4 pt-6 md:px-8"><div className="mx-auto max-w-2xl">
      <Link to="/journal" className="inline-flex items-center gap-2 text-sm text-muted hover:text-fg"><Hi icon={ArrowLeft01Icon} size={16} />Retour au carnet</Link>
      <div className="mt-5 flex items-end justify-between gap-4"><div><h1 className="font-display text-3xl font-medium">Cartes à gratter</h1><p className="mt-1 text-sm text-muted">Tes récompenses sont liées à ton compte Supabase et utilisables depuis mobile ou Web.</p></div><span className="inline-flex size-12 shrink-0 items-center justify-center rounded-full bg-primary/10 text-primary"><Hi icon={TicketsIcon} size={22} /></span></div>
      {loading ? <div className="mt-8 grid gap-4 sm:grid-cols-2">{Array.from({ length: 2 }).map((_, i) => (<div key={i} className="h-48 animate-pulse rounded-[28px] bg-surface shadow-[var(--shadow-border)]" />))}</div> : cards.length === 0 ? <div className="mt-8 rounded-[28px] bg-surface p-8 text-center shadow-[var(--shadow-border)]"><p className="font-display text-xl">Aucune carte disponible</p><p className="mt-2 text-sm text-muted">Les prochaines récompenses apparaîtront ici après une activité Yonwa.</p><Link to="/explore" className="mt-5 inline-flex"><Button>Explorer les expériences</Button></Link></div> : <div className="mt-8 grid gap-4 sm:grid-cols-2">{cards.map((card) => <ScratchCardTile key={card.id} card={card} onReveal={() => void reveal(card)} revealing={revealingId === card.id} />)}</div>}
    </div></div>
  );
}

function ScratchCardTile({ card, onReveal, revealing }: { card: ScratchCard; onReveal: () => void; revealing: boolean }) {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const [scratching, setScratching] = useState(false);
  const [progress, setProgress] = useState(0);
  useEffect(() => { const canvas = canvasRef.current; if (!canvas || card.status !== "UNSCRATCHED") return; const context = canvas.getContext("2d"); if (!context) return; context.fillStyle = "#1E293B"; context.fillRect(0, 0, canvas.width, canvas.height); context.fillStyle = "#EF8E0E"; context.font = "600 15px Jost, sans-serif"; context.textAlign = "center"; context.fillText("Gratte pour révéler", canvas.width / 2, canvas.height / 2); }, [card.status]);
  function scratch(clientX: number, clientY: number) { const canvas = canvasRef.current; if (!canvas || card.status !== "UNSCRATCHED" || progress >= 1) return; const context = canvas.getContext("2d"); if (!context) return; const rect = canvas.getBoundingClientRect(); context.globalCompositeOperation = "destination-out"; context.beginPath(); context.arc((clientX - rect.left) * canvas.width / rect.width, (clientY - rect.top) * canvas.height / rect.height, 25, 0, Math.PI * 2); context.fill(); const pixels = context.getImageData(0, 0, canvas.width, canvas.height).data; let cleared = 0; for (let index = 3; index < pixels.length; index += 4) if (pixels[index] === 0) cleared += 1; const next = cleared / (pixels.length / 4); setProgress(next); if (next > 0.35) onReveal(); }
  const revealed = card.status !== "UNSCRATCHED" || progress > 0.35;
  return <article className="relative overflow-hidden rounded-[28px] bg-surface p-5 shadow-[var(--shadow-border)]"><div className="flex min-h-44 flex-col items-center justify-center rounded-[22px] bg-gradient-to-br from-primary/15 via-surface to-raised p-5 text-center"><span className="text-4xl">{revealed ? "🎉" : "🎁"}</span><h2 className="mt-3 font-display text-xl font-medium text-primary">{revealed ? rewardLabel(card) : "Une surprise t’attend"}</h2><p className="mt-2 text-sm text-muted">{revealed ? rewardDescription(card) : "Gratte la surface pour connaître ta récompense."}</p></div>{card.status === "UNSCRATCHED" && !revealed ? <canvas ref={canvasRef} width={340} height={180} className="absolute inset-5 h-[calc(100%-40px)] w-[calc(100%-40px)] cursor-pointer rounded-[22px]" onMouseDown={() => setScratching(true)} onMouseUp={() => setScratching(false)} onMouseLeave={() => setScratching(false)} onMouseMove={(event) => scratching && scratch(event.clientX, event.clientY)} onTouchStart={() => setScratching(true)} onTouchEnd={() => setScratching(false)} onTouchMove={(event) => { const touch = event.touches[0]; if (touch) scratch(touch.clientX, touch.clientY); }} aria-label="Gratter la carte" /> : null}{card.status === "UNSCRATCHED" && revealed && !revealing ? <Button className="mt-4 w-full" onClick={onReveal}>Révéler la récompense</Button> : null}{revealing ? <p className="mt-4 text-center text-sm text-muted">Validation sécurisée…</p> : null}<p className="mt-4 text-center text-[11px] uppercase tracking-wide text-faint">{card.status}</p></article>;
}

function rewardLabel(card: ScratchCard) { if (card.rewardType === "PERCENT_DISCOUNT") return `Réduction ${card.rewardValue ?? 0}%`; if (card.rewardType === "FIXED_DISCOUNT") return `Bon de ${card.rewardValue ?? 0} FCFA`; if (card.rewardType === "FREE_TICKET") return "Ticket offert"; return "Cadeau Yonwa"; }
function rewardDescription(card: ScratchCard) { return card.expiresAt ? `Valable jusqu’au ${new Date(card.expiresAt).toLocaleDateString("fr-FR")}.` : "Ta récompense est enregistrée dans ton compte Yonwa."; }
function EmptyState({ title, body, onClick }: { title: string; body: string; onClick: () => void }) { return <div className="mx-auto max-w-sm px-6 py-20 text-center"><span className="inline-flex size-14 items-center justify-center rounded-full bg-raised text-muted"><Hi icon={TicketsIcon} size={24} /></span><h1 className="mt-4 font-display text-2xl font-medium">{title}</h1><p className="mt-2 text-sm text-muted">{body}</p><Button className="mt-6" onClick={onClick}>Se connecter</Button></div>; }
