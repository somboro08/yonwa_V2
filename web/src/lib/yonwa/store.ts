import { create } from "zustand";
import { persist } from "zustand/middleware";
import type { Booking, ChatMessage, EventItem, Experience, LocalUser } from "./types";
import { uid } from "./format";
import { EVENTS, EXPERIENCES } from "./data";
import { loadBookings, loadEvents, loadExperiences, loadFavorites, saveChatMessage, toggleFavoriteInDb } from "./supabase";

export interface YonwaState {
  theme: "light" | "dark";
  user: LocalUser | null;
  experiences: Experience[];
  events: EventItem[];
  catalogLoading: boolean;
  accountLoading: boolean;
  onboardingDone: boolean;
  splashSeen: boolean;
  interests: string[];
  preferredCity: string;
  travelStyle: string;
  favorites: string[];
  bookings: Booking[];
  chat: ChatMessage[];
  assistantOpen: boolean;
  authOpen: boolean;
  setTheme: (theme: "light" | "dark") => void;
  toggleTheme: () => void;
  setSplashSeen: () => void;
  completeOnboarding: (preferences: { interests: string[]; preferredCity: string; travelStyle: string }) => void;
  signIn: (user: Omit<LocalUser, "id"> & { id?: string }) => void;
  setUser: (user: LocalUser | null) => void;
  signOut: () => void;
  hydrateCatalog: () => Promise<void>;
  hydrateAccount: (user: LocalUser) => Promise<void>;
  toggleFavorite: (id: string) => Promise<void>;
  addBooking: (booking: Booking) => void;
  replaceBookings: (bookings: Booking[]) => void;
  cancelBooking: (id: string) => void;
  pushChat: (message: Omit<ChatMessage, "id" | "createdAt">) => Promise<void>;
  clearChat: () => void;
  addExperience: (experience: Experience) => void;
  setAssistantOpen: (open: boolean) => void;
  setAuthOpen: (open: boolean) => void;
}

export const useYonwa = create<YonwaState>()(
  persist(
    (set, get) => ({
      theme: "light",
      user: null,
      experiences: EXPERIENCES,
      events: EVENTS,
      catalogLoading: true,
      accountLoading: false,
      onboardingDone: false,
      splashSeen: false,
      interests: [],
      preferredCity: "all",
      travelStyle: "solo",
      favorites: [],
      bookings: [],
      chat: [],
      assistantOpen: false,
      authOpen: false,
      setTheme: (theme) => set({ theme }),
      toggleTheme: () => set({ theme: get().theme === "dark" ? "light" : "dark" }),
      setSplashSeen: () => set({ splashSeen: true }),
      completeOnboarding: (preferences) => set({ onboardingDone: true, ...preferences }),
      signIn: (user) => set({ user: { ...user, id: user.id ?? uid("user") }, authOpen: false }),
      setUser: (user) => set({ user, authOpen: false }),
      signOut: () => set({ user: null, favorites: [], bookings: [], chat: [] }),
      hydrateCatalog: async () => {
        set({ catalogLoading: true });
        try {
          const [experiences, events] = await Promise.all([loadExperiences(), loadEvents()]);
          set({ experiences, events });
        } catch {
          // Cataloge local déjà en place : on garde les données de secours.
        } finally {
          set({ catalogLoading: false });
        }
      },
      hydrateAccount: async (user) => {
        set({ user, accountLoading: true });
        const [favorites, bookings] = await Promise.all([loadFavorites(user.id), loadBookings(user.id)]);
        set({ favorites, bookings, accountLoading: false });
      },
      toggleFavorite: async (id) => {
        const previous = get().favorites;
        const isFavorite = previous.includes(id);
        set({ favorites: isFavorite ? previous.filter((favorite) => favorite !== id) : [...previous, id] });
        const user = get().user;
        if (!user) return;
        const ok = await toggleFavoriteInDb(user.id, id, isFavorite);
        if (!ok) set({ favorites: previous });
      },
      addBooking: (booking) => set({ bookings: [booking, ...get().bookings.filter((item) => item.id !== booking.id)] }),
      replaceBookings: (bookings) => set({ bookings }),
      cancelBooking: (id) => set({ bookings: get().bookings.map((booking) => booking.id === id ? { ...booking, status: "annulée" } : booking) }),
      pushChat: async (message) => {
        const entry: ChatMessage = { ...message, id: uid("msg"), createdAt: new Date().toISOString() };
        set({ chat: [...get().chat, entry] });
        const user = get().user;
        if (user) {
          try {
            await saveChatMessage(user.id, entry);
          } catch {
            // The local history remains available if the network is unavailable.
          }
        }
      },
      clearChat: () => set({ chat: [] }),
      addExperience: (experience) => set({ experiences: [experience, ...get().experiences.filter((e) => e.id !== experience.id)] }),
      setAssistantOpen: (assistantOpen) => set({ assistantOpen }),
      setAuthOpen: (authOpen) => set({ authOpen }),
    }),
    {
      name: "yonwa-web",
      partialize: (state) => ({
        theme: state.theme,
        onboardingDone: state.onboardingDone,
        splashSeen: state.splashSeen,
        interests: state.interests,
        preferredCity: state.preferredCity,
        travelStyle: state.travelStyle,
      }),
      onRehydrateStorage: () => (state) => {
        // Grio conversations live only for the current page session.
        // Also clears any chat persisted by older versions of the app.
        state?.clearChat();
      },
    },
  ),
);
