export type Category = string;

export type City = string;

export type BookingStatus = "confirmée" | "en attente" | "annulée";
export type PaymentMethod = "espèces" | "mobile";

export interface Experience {
  id: string;
  title: string;
  tagline: string;
  description: string;
  includes: string[];
  city: City;
  category: Category;
  guideName: string;
  guideId: string;
  guideBio: string;
  images: string[];
  rating: number;
  reviewCount: number;
  bookingsCount: number;
  duration: string;
  groupSize: string;
  priceFcfa: number;
  latitude: number;
  longitude: number;
}

export interface EventItem {
  id: string;
  title: string;
  subtitle: string;
  description: string;
  city: City;
  posterUrl: string;
  eventDate: string;
}

export interface EventMedia {
  id: string;
  eventId: string;
  mediaUrl: string;
  mediaType: "image" | "video";
  title?: string;
  year?: number;
}

export interface EventComment {
  id: string;
  eventId: string;
  author: string;
  content: string;
  createdAt: string;
}

export interface ImmersiveContent {
  id: string;
  artisanId: string;
  experienceId?: string;
  title: string;
  description?: string;
  mediaUrl: string;
  mediaType: "image" | "video";
  thumbnailUrl?: string;
  durationSeconds?: number;
  allowDownload: boolean;
  viewCount: number;
  reactionCount: number;
  commentCount: number;
  savedCount: number;
  createdAt: string;
  artisanName?: string;
  experienceTitle?: string;
}

export interface ImmersiveComment {
  id: string;
  contentId: string;
  userId: string;
  author: string;
  body: string;
  parentId?: string;
  likeCount: number;
  createdAt: string;
}

export interface Review {
  id: string;
  experienceId: string;
  author: string;
  rating: number;
  comment: string;
  createdAt: string;
}

export interface Booking {
  id: string;
  experienceId: string;
  experienceTitle: string;
  experienceImageUrl: string;
  fullName: string;
  phone: string;
  participants: number;
  date: string;
  slot: string;
  totalFcfa: number;
  status: BookingStatus;
  paymentMethod: PaymentMethod;
  paymentStatus?: "pending" | "paid" | "failed" | "refunded";
  ticketCount?: number;
  createdAt: string;
}

export interface Ticket {
  id: string;
  bookingId: string;
  experienceId: string;
  ticketCode: string;
  qrToken: string;
  status: "VALID" | "USED" | "EXPIRED" | "CANCELLED";
  ticketType: string;
  validFrom?: string;
  validUntil?: string;
}

export interface Conversation {
  id: string;
  bookingId?: string;
  experienceId?: string;
  experienceTitle: string;
  participantOne: string;
  participantTwo: string;
  participantTwoName?: string;
  lastMessage?: string;
  lastMessageAt?: string;
  createdAt: string;
}

export interface Message {
  id: string;
  conversationId: string;
  senderId: string;
  content: string;
  createdAt: string;
}

export interface TimeSlot {
  id: string;
  artisanId: string;
  experienceId?: string;
  title?: string;
  startTime: string;
  endTime: string;
  slotDate?: string;
  recurrence: "once" | "daily" | "weekly";
  validFrom?: string;
  validUntil?: string;
  dayOfWeek?: number;
  isActive: boolean;
}

export interface AvailableSlot {
  id: string;
  title?: string;
  startTime: string;
  endTime: string;
}

export interface ScratchCard {
  id: string;
  status: "UNSCRATCHED" | "REVEALED" | "USED" | "EXPIRED";
  rewardType?: string;
  rewardValue?: number;
  experienceId?: string;
  expiresAt?: string;
}

export interface LocalUser {
  id: string;
  displayName: string;
  email: string;
  phone: string;
  bio?: string;
  avatarUrl?: string;
  isArtisan: boolean;
  isAdmin?: boolean;
}

export interface ChatMessage {
  id: string;
  role: "user" | "assistant";
  content: string;
  experienceIds: string[];
  experienceId?: string;
  createdAt: string;
}

export interface Notification {
  id: string;
  title: string;
  body: string;
  type: string;
  read: boolean;
  createdAt: string;
  actionUrl?: string;
}

export const CATEGORY_META: Record<
  Category,
  { label: string; token: "cat-danse" | "cat-gastro" | "cat-craft" | "cat-culture" }
> = {
  danse: { label: "Arts & Musique", token: "cat-danse" },
  gastronomie: { label: "Gastronomie", token: "cat-gastro" },
  sculpture: { label: "Sculpture", token: "cat-craft" },
  artisanat: { label: "Artisanat", token: "cat-craft" },
  culture: { label: "Culture", token: "cat-culture" },
};

export const CITIES: City[] = [
  "Cotonou",
  "Ouidah",
  "Porto-Novo",
  "Abomey",
  "Ganvié",
];
