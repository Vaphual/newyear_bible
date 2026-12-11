import {
  createContext,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from "react";
import type { User } from "@supabase/supabase-js";
import { supabase, type Language } from "./lib";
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
      (localStorage.getItem("fgaim-language") as Language) || "en",
    );
  async function load(id: string) {
    const { data, error } = await supabase!
      .from("profiles")
      .select("*")
      .eq("id", id)
      .single();
    if (!error && data) {
      setProfile(data);
      updateLanguage(data.preferred_language);
    }
  }
  useEffect(() => {
    if (!supabase) {
      setLoading(false);
      return;
    }
    let live = true;
    supabase.auth
      .getSession()
      .then(async ({ data, error }) => {
        if (!live) return;
        setUser(data.session?.user ?? null);
        if (data.session?.user) await load(data.session.user.id);
        setLoading(false);
        if (error) console.error(error.message);
      })
      .catch(() => setLoading(false));
    const { data } = supabase.auth.onAuthStateChange((_event, session) => {
      setUser(session?.user ?? null);
      if (session?.user) setTimeout(() => void load(session.user.id), 0);
      else setProfile(null);
    });
    return () => {
      live = false;
      data.subscription.unsubscribe();
    };
  }, []);
  async function setLanguage(l: Language) {
    if (user && supabase) {
      const { error } = await supabase
        .from("profiles")
        .update({ preferred_language: l })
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
