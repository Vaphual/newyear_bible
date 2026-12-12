import {
  createContext,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from "react";
import type { User } from "@supabase/supabase-js";
import { supabase, normalizeLanguage, storedLanguage, type Language } from "./lib";
type Profile = {
  first_name: string;
  last_name: string;
  email: string;
  preferred_language: Language;
};
const Context = createContext<{
  user: User | null;
  loading: boolean;
  profile: Profile | null;
  language: Language;
  setLanguage: (l: Language) => Promise<void>;
  refresh: () => Promise<void>;
}>({
  user: null,
  loading: true,
  profile: null,
  language: "en",
  setLanguage: async () => {},
  refresh: async () => {},
});
export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null),
    [loading, setLoading] = useState(true),
    [profile, setProfile] = useState<Profile | null>(null),
    [language, updateLanguage] = useState<Language>(
      normalizeLanguage(localStorage.getItem("fgaim-language")) || "en",
    );
  async function load(id: string, signal?: AbortSignal) {
    const { data, error } = await supabase!
      .from("profiles")
      .select("*")
      .eq("id", id)
      .abortSignal(signal ?? new AbortController().signal)
      .single();
    if (!error && data && !signal?.aborted) {
      const preferred = normalizeLanguage(data.preferred_language) || "en";
      setProfile({ ...data, preferred_language: preferred });
      updateLanguage(preferred);
    }
  }
  useEffect(() => {
    if (!supabase) {
      setLoading(false);
      return;
    }
    let live = true;
    let receivedAuthEvent = false;
    supabase.auth
      .getSession()
      .then(({ data, error }) => {
        if (!live || receivedAuthEvent) return;
        setUser(data.session?.user ?? null);
        setLoading(false);
        if (error) console.error(error.message);
      })
      .catch(() => { if (live && !receivedAuthEvent) setLoading(false); });
    const { data } = supabase.auth.onAuthStateChange((_event, session) => {
      if (!live) return;
      receivedAuthEvent = true;
      setUser(session?.user ?? null);
      setLoading(false);
    });
    return () => {
      live = false;
      data.subscription.unsubscribe();
    };
  }, []);
  // Profile details must not block OAuth completion or member-page routing.
  const userId = user?.id;
  useEffect(() => {
    setProfile(null);
    if (!userId || !supabase) return;
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 15000);
    void load(userId, controller.signal)
      .catch((e) => { if (!controller.signal.aborted) console.error(e); })
      .finally(() => clearTimeout(timeout));
    return () => {
      clearTimeout(timeout);
      controller.abort();
    };
  }, [userId]);
  async function setLanguage(l: Language) {
    if (user && supabase) {
      const { error } = await supabase
        .from("profiles")
        .update({ preferred_language: storedLanguage(l) })
        .eq("id", user.id);
      if (error) throw error;
    }
    updateLanguage(l);
    localStorage.setItem("fgaim-language", l);
  }
  return (
    <Context.Provider
      value={{
        user,
        loading,
        profile,
        language,
        setLanguage,
        refresh: async () => {
          if (user) await load(user.id);
        },
      }}
    >
      {children}
    </Context.Provider>
  );
}
export const useAuth = () => useContext(Context);
