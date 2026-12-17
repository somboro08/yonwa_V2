import { useEffect, useRef, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowLeft01Icon, SentIcon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { loadConversations, loadMessages, sendMessage } from "@/lib/yonwa/supabase";
import type { Conversation, Message } from "@/lib/yonwa/types";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { toast } from "sonner";
import { ListRowsSkeleton } from "@/components/skeleton";

export const Route = createFileRoute("/conversation/$id")({ component: ConversationPage });
function ConversationPage() {
  const { id } = Route.useParams(); const user = useYonwa((state: YonwaState) => state.user); const [conversation, setConversation] = useState<Conversation | null>(null); const [messages, setMessages] = useState<Message[]>([]); const [draft, setDraft] = useState(""); const [sending, setSending] = useState(false); const [loading, setLoading] = useState(false); const bottomRef = useRef<HTMLDivElement | null>(null);
  useEffect(() => { if (!user) return; let alive = true; setLoading(true); void Promise.all([loadConversations(user.id), loadMessages(id)]).then(([items, msgs]) => { if (!alive) return; setConversation(items.find((item) => item.id === id) ?? null); setMessages(msgs); }).finally(() => { if (alive) setLoading(false); }); return () => { alive = false; }; }, [id, user]);
  useEffect(() => { bottomRef.current?.scrollIntoView({ behavior: "smooth" }); }, [messages]);
  if (!user) return <div className="px-6 py-16 text-center">Connecte-toi pour accéder à cette conversation.</div>;
  const currentUser = user;
  async function submit(event: React.FormEvent) { event.preventDefault(); if (!draft.trim() || sending) return; setSending(true); try { const message = await sendMessage(id, currentUser.id, draft); setMessages((items) => [...items, message]); setDraft(""); } catch (error) { toast.error(error instanceof Error ? error.message : "Message impossible à envoyer."); } finally { setSending(false); } }
  return <div className="flex min-h-[calc(100dvh-80px)] flex-col px-4 pt-5 md:px-8"><div className="mx-auto flex w-full max-w-2xl flex-1 flex-col"><Link to="/conversations" className="inline-flex items-center gap-2 text-sm text-muted"><Hi icon={ArrowLeft01Icon} size={16} />Messages</Link><div className="mt-5 border-b border-border pb-4"><h1 className="font-display text-2xl">{conversation?.participantTwoName ?? "Artisan"}</h1><p className="text-xs text-muted">{conversation?.experienceTitle ?? "Conversation Yonwa"}</p></div><div className="flex-1 space-y-3 overflow-y-auto py-5">{loading ? <ListRowsSkeleton count={4} variant="row" /> : messages.length === 0 ? <p className="py-12 text-center text-sm text-muted">Aucun message. Envoie le premier.</p> : messages.map((message) => <div key={message.id} className={`flex ${message.senderId === currentUser.id ? "justify-end" : "justify-start"}`}><div className={`max-w-[78%] rounded-2xl px-4 py-2.5 text-sm ${message.senderId === currentUser.id ? "rounded-br-md bg-fg text-bg" : "rounded-bl-md bg-surface shadow-[var(--shadow-border)]"}`}>{message.content}<span className="mt-1 block text-[10px] opacity-60">{new Date(message.createdAt).toLocaleTimeString("fr-FR", { hour: "2-digit", minute: "2-digit" })}</span></div></div>)}<div ref={bottomRef} /></div><form onSubmit={submit} className="flex gap-2 border-t border-border py-4"><Input value={draft} onChange={(event) => setDraft(event.target.value)} placeholder="Écris un message…" aria-label="Message" /><Button type="submit" size="icon" disabled={sending} aria-label="Envoyer"><Hi icon={SentIcon} size={16} /></Button></form></div></div>;
}
