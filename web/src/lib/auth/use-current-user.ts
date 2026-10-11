import { useEffect, useState } from "react";
import type { User } from "@supabase/supabase-js";
import { authEnabled } from "./client";
import { getSupabase } from "@/lib/yonwa/supabase";

export type AppUser = {
  id: string;
  displayName: string | null;
  primaryEmail: string | null;
  profileImageUrl: string | null;
  isDevFallback: boolean;
};

export type CurrentUserState = { user: AppUser | null; isPending: boolean };

export const DEV_USER: AppUser = {
  id: "dev-user",
  displayName: "Dev User",
  primaryEmail: "dev@example.com",
  profileImageUrl: null,
  isDevFallback: true,
};

function toAppUser(user: User): AppUser {
  const metadata = user.user_metadata ?? {};
  return {
    id: user.id,
    displayName: (metadata.display_name as string | undefined) ?? (metadata.full_name as string | undefined) ?? (metadata.name as string | undefined) ?? null,
    primaryEmail: user.email ?? null,
    profileImageUrl: (metadata.avatar_url as string | undefined) ?? (metadata.picture as string | undefined) ?? null,
    isDevFallback: false,
  };
}

/** Supabase Auth is the shared identity source for the web and Flutter clients. */
export function useCurrentUserState(): CurrentUserState {
  const [state, setState] = useState<CurrentUserState>(() =>
    !authEnabled ? { user: DEV_USER, isPending: false } : { user: null, isPending: true },
  );

  useEffect(() => {
    if (!authEnabled) {
      setState({ user: DEV_USER, isPending: false });
      return;
    }
    const supabase = getSupabase();
    if (!supabase) {
      setState({ user: null, isPending: false });
      return;
    }

    let active = true;
    void supabase.auth.getSession().then(({ data }) => {
      if (active) setState({ user: data.session?.user ? toAppUser(data.session.user) : null, isPending: false });
    }).catch(() => {
      if (active) setState({ user: null, isPending: false });
    });
    const { data: listener } = supabase.auth.onAuthStateChange((_event, session) => {
      if (active) setState({ user: session?.user ? toAppUser(session.user) : null, isPending: false });
    });
    return () => {
      active = false;
      listener.subscription.unsubscribe();
    };
  }, []);

  return state;
}

export function useCurrentUser(): AppUser | null {
  return useCurrentUserState().user;
}
