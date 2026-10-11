import { useState } from "react";
import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { ArrowLeft01Icon, Camera01Icon } from "@/lib/hi";
import { Hi } from "@/lib/icons";
import { Button } from "@/components/ui/button";
import { Input, Label } from "@/components/ui/input";
import { updateProfileInDb, uploadAvatarInDb } from "@/lib/yonwa/supabase";
import { useYonwa, type YonwaState } from "@/lib/yonwa/store";
import { toast } from "sonner";

export const Route = createFileRoute("/edit-profile")({ component: EditProfile });

function EditProfile() {
  const navigate = useNavigate();
  const user = useYonwa((state: YonwaState) => state.user);
  const setUser = useYonwa((state: YonwaState) => state.setUser);
  const [name, setName] = useState(user?.displayName ?? "");
  const [phone, setPhone] = useState(user?.phone ?? "");
  const [bio, setBio] = useState(user?.bio ?? "");
  const [isArtisan, setIsArtisan] = useState(user?.isArtisan ?? false);
  const [avatarFile, setAvatarFile] = useState<File | null>(null);
  const [avatarPreview, setAvatarPreview] = useState(user?.avatarUrl ?? "");
  const [loading, setLoading] = useState(false);
  const currentUser = user;

  if (!currentUser) return <div className="mx-auto max-w-sm px-6 py-20 text-center"><p>Connecte-toi pour modifier ton profil.</p></div>;

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    if (!currentUser) return;
    if (!name.trim()) return;
    setLoading(true);
    try {
      let avatarUrl = currentUser.avatarUrl;
      if (avatarFile) avatarUrl = await uploadAvatarInDb(currentUser.id, avatarFile);
      const ok = await updateProfileInDb(currentUser.id, { displayName: name.trim(), phone: phone.trim(), bio: bio.trim(), isArtisan });
      if (!ok) throw new Error("Profil non synchronisé");
      setUser({ ...currentUser, displayName: name.trim(), phone: phone.trim(), bio: bio.trim(), isArtisan, avatarUrl });
      toast.success("Profil mis à jour");
      void navigate({ to: "/profile" });
    } catch (error) {
      toast.error(error instanceof Error ? error.message : "Impossible de mettre à jour le profil.");
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="px-4 pt-6 md:px-8">
      <div className="mx-auto max-w-lg">
        <Link to="/profile" className="inline-flex items-center gap-2 text-sm text-muted"><Hi icon={ArrowLeft01Icon} size={16} /> Retour au profil</Link>
        <h1 className="mt-5 font-display text-3xl font-medium">Modifier mon profil</h1>
        <form onSubmit={submit} className="mt-6 space-y-4 rounded-[28px] bg-surface p-6 shadow-[var(--shadow-border)]">
          <div className="flex flex-col items-center gap-3 pb-2">
            <div className="relative">
              <span className="inline-flex size-24 items-center justify-center overflow-hidden rounded-full bg-primary text-3xl font-semibold text-primary-fg">
                {avatarPreview ? <img src={avatarPreview} alt="Avatar" className="size-full object-cover" /> : name.slice(0, 1).toUpperCase() || "U"}
              </span>
              <label htmlFor="profile-avatar" className="absolute right-0 bottom-0 inline-flex size-9 cursor-pointer items-center justify-center rounded-full bg-fg text-bg shadow-lg" aria-label="Changer la photo de profil"><Hi icon={Camera01Icon} size={16} /></label>
              <input id="profile-avatar" type="file" accept="image/jpeg,image/png,image/webp,image/avif" className="sr-only" onChange={(event) => { const file = event.target.files?.[0] ?? null; setAvatarFile(file); if (file) setAvatarPreview(URL.createObjectURL(file)); }} />
            </div>
            <p className="text-xs text-muted">Ajoute une photo de profil</p>
          </div>
          <div><Label htmlFor="profile-name">Nom d'affichage</Label><Input id="profile-name" value={name} onChange={(event) => setName(event.target.value)} required /></div>
          <div><Label htmlFor="profile-phone">Téléphone</Label><Input id="profile-phone" value={phone} onChange={(event) => setPhone(event.target.value)} placeholder="+229 01 00 00 00" /></div>
          <div><Label htmlFor="profile-bio">Biographie / À propos</Label><textarea id="profile-bio" value={bio} onChange={(event) => setBio(event.target.value)} rows={3} placeholder="Parle un peu de toi et de ce que tu aimes partager..." className="w-full rounded-2xl bg-raised p-4 text-sm outline-none placeholder:text-faint" /></div>
          <div><Label>Email</Label><Input value={currentUser.email} disabled /></div>
          <label className="flex items-start gap-3 rounded-2xl bg-raised px-3 py-3 text-sm"><input type="checkbox" checked={isArtisan} onChange={(event) => setIsArtisan(event.target.checked)} className="mt-0.5" /><span><span className="block font-medium">Mode artisan / guide local</span><span className="mt-0.5 block text-xs text-muted">Propose des expériences culturelles aux voyageurs.</span></span></label>
          <Button type="submit" size="lg" className="w-full" disabled={loading}>{loading ? "Enregistrement..." : "Enregistrer"}</Button>
        </form>
      </div>
    </div>
  );
}
