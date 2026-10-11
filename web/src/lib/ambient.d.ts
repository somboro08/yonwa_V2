// Ambient declarations for packages with incomplete installations
// (npm install was interrupted by ENOSPC - no space left on device)

declare module "tailwind-merge" {
  export function twMerge(...classLists: (string | undefined | null | false)[]): string;
  export function extendTailwindMerge(config: Record<string, unknown>): typeof twMerge;
}

declare module "zustand" {
  type SetState<T> = (partial: Partial<T> | ((state: T) => Partial<T>)) => void;
  type GetState<T> = () => T;
  type StateCreator<T> = (set: SetState<T>, get: GetState<T>) => T;

  export function create<T>(): (fn: StateCreator<T>) => UseBoundStore<T>;
  export function create<T>(fn: StateCreator<T>): UseBoundStore<T>;

  export interface UseBoundStore<T> {
    (): T;
    <U>(selector: (state: T) => U): U;
    getState(): T;
    setState(partial: Partial<T> | ((state: T) => Partial<T>)): void;
    subscribe(listener: (state: T, prevState: T) => void): () => void;
    destroy(): void;
  }
}

declare module "zustand/middleware" {
  type SetState<T> = (partial: Partial<T> | ((state: T) => Partial<T>)) => void;
  type GetState<T> = () => T;
  type StateCreator<T> = (set: SetState<T>, get: GetState<T>) => T;

  export interface PersistOptions<T> {
    name: string;
    partialize?: (state: T) => Partial<T>;
    storage?: unknown;
    version?: number;
    migrate?: (persistedState: unknown, version: number) => T | Promise<T>;
    merge?: (persistedState: unknown, currentState: T) => T;
    skipHydration?: boolean;
  }

  export function persist<T>(
    fn: StateCreator<T>,
    options: PersistOptions<T>
  ): StateCreator<T>;

  export function devtools<T>(fn: StateCreator<T>, options?: { name?: string }): StateCreator<T>;
  export function immer<T>(fn: StateCreator<T>): StateCreator<T>;
  export function subscribeWithSelector<T>(fn: StateCreator<T>): StateCreator<T>;
}

