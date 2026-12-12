import {
  useEffect,
  useRef,
  useState,
  type FormEvent,
  type ReactNode,
} from "react";
import {
  Link,
  Navigate,
  Route,
  Routes,
  useLocation,
  useNavigate,
} from "react-router-dom";
import {
  ArrowRight,
  BookOpen,
  Share2,
  Download,
  Printer,
  Menu,
  X,
  Mail,
  LockKeyhole,
  Eye,
  EyeOff,
  Check,
  ArrowUpRight,
  ShieldCheck,
  Upload,
  LogOut,
  Globe,
} from "lucide-react";
import { exportVerseCard } from "./export";
import Papa from "papaparse";
import { useAuth } from "./auth";
import {
  configured,
  supabase,
  languages,
  preview,
  errorMessage,
  getTranslation,
  normalizeLanguage,
  storedLanguage,
  type Assignment,
  type Language,
} from "./lib";
import { BibleVerseCard } from "./components/VerseCard";
import { ShareVerseDialog } from "./components/ShareVerseDialog";
function LanguageSelector({ large = false }: { large?: boolean }) {
  const { language, setLanguage } = useAuth();
  const [error, setError] = useState("");
  return (
    <>
      <div
        className={large ? "language-tabs" : "language-select"}
        aria-label="Bible language"
      >
        {large ? (
          languages.map((l) => (
            <button
              key={l.code}
              className={language === l.code ? "selected" : ""}
              onClick={() =>
                void setLanguage(l.code).catch((e) => setError(errorMessage(e)))
              }
              lang={l.htmlLang}
            >
              {l.label}
            </button>
          ))
        ) : (
          <>
            <Globe size={14} />
            <select
              aria-label="Preferred Bible language"
              value={language}
              onChange={(e) =>
                void setLanguage(e.target.value as Language).catch((e) =>
                  setError(errorMessage(e)),
                )
              }
            >
              {languages.map((l) => (
                <option key={l.code} value={l.code}>
                  {l.label}
                </option>
              ))}
            </select>
          </>
        )}
      </div>
      {error && (
        <p role="alert" className="error">
          {error}
        </p>
      )}
    </>
  );
}
function Navbar() {
  const { user } = useAuth();
  const [open, setOpen] = useState(false),
    [scrolled, setScrolled] = useState(false);
  const location = useLocation();
  useEffect(() => {
    const f = () => setScrolled(window.scrollY > 24);
    window.addEventListener("scroll", f);
    return () => window.removeEventListener("scroll", f);
  }, []);
  useEffect(() => {
    setOpen(false);
    window.scrollTo(0, 0);
  }, [location.pathname]);
  return (
    <header className={`navbar ${scrolled ? "scrolled" : ""}`}>
      <div className="nav-wrap">
        <Link to="/" aria-label="FGAIM home" className="brand">
          <img
            src="/assets/fgaim-logo-original.png"
            alt="Full Gospel Assembly International Ministries"
          />
          <span>
            FULL GOSPEL ASSEMBLY
            <br />
            <b>INTERNATIONAL MINISTRIES</b>
          </span>
        </Link>
        <button
          className="menu-toggle"
          aria-label={open ? "Close menu" : "Open menu"}
          aria-expanded={open}
          onClick={() => setOpen(!open)}
        >
          {open ? <X /> : <Menu />}
        </button>
        <nav className={open ? "open" : ""}>
          <Link className={location.pathname === "/" ? "active" : ""} to="/">
            Home
          </Link>
          {user ? (
            <>
              <Link to="/my-verse">My Verse</Link>
              <Link to="/profile">Profile</Link>
              <button
                className="nav-link"
                onClick={() => void supabase?.auth.signOut()}
              >
                Logout <LogOut size={13} />
              </button>
            </>
          ) : (
            <>
              <a href="/#about">About</a>
              <Link
                className={location.pathname === "/login" ? "active" : ""}
                to="/login"
              >
                Login
              </Link>
              <Link className="button small" to="/login">
                Get My Verse <ArrowUpRight size={16} />
              </Link>
            </>
          )}
        </nav>
      </div>
    </header>
  );
}
function Footer() {
  return (
    <footer>
      <Link to="/" className="footer-brand">
        FGAIM <span>·</span> 2027
      </Link>
      <p>Rooted in His Word. Growing together in faith.</p>
      <small>Full Gospel Assembly International Ministries</small>
    </footer>
  );
}
function Home() {
  const { user, loading, language } = useAuth();
  const userId = user?.id;
  const card = useRef<HTMLDivElement>(null);
  const [shareOpen, setShareOpen] = useState(false);
  const [result, setResult] = useState<{ userId: string; assignment: Assignment | null; failed: boolean } | null>(null);
  useEffect(() => {
    setShareOpen(false);
    if (!userId || !supabase) return;
    let live = true;
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 15000);
    void Promise.resolve(supabase.from("verse_assignments").select("*").eq("year", 2027)
      .abortSignal(controller.signal).maybeSingle())
      .then(({ data, error }) => {
        if (live) setResult({ userId, assignment: error ? null : data, failed: !!error });
      })
      .catch(() => { if (live) setResult({ userId, assignment: null, failed: true }); })
      .finally(() => clearTimeout(timeout));
    return () => { live = false; clearTimeout(timeout); controller.abort(); };
  }, [userId]);
  const memberResult = userId && result?.userId === userId ? result : null;
  const assignment = memberResult?.assignment ?? null;
  const checkingVerse = loading || (!!userId && !memberResult);
  const assignedLanguage = normalizeLanguage(assignment?.language_code) || language;
  const translation = getTranslation(assignment, assignedLanguage);
  return (
    <>
      <section className="hero">
        <div className="hero-photo" />
        <div className="diagonals" />
        <div className={`hero-content ${assignment ? "has-assigned-verse" : ""}`}>
          <div className="home-intro">
            <div className="eyebrow">
              <span /> FAITH FOR A NEW BEGINNING
            </div>
            <h1>
              New Year
              <br />
              Bible Verse <em>2027</em>
            </h1>
            <div className="headline-rule" />
            <p className="tagline">A VERSE. A YEAR. A BRIGHTER TOMORROW.</p>
            <p className="hero-description">
              {assignment
                ? "Your verse for 2027 is here. Carry His promise with you throughout the year."
                : "Let God’s Word be your daily encouragement in 2027. Receive your own Bible verse and carry His promises throughout the year."}
            </p>
            {checkingVerse ? <p className="home-verse-loading" role="status">Loading your verse…</p> : assignment ? (
              <button className="button" disabled={!translation} onClick={() => setShareOpen(true)}>
                Share <Share2 size={18} />
              </button>
            ) : (
              <Link className="button" to={user ? "/my-verse" : "/login"}>
                {memberResult?.failed ? "My Verse" : "Get My Verse"} <ArrowRight size={18} />
              </Link>
            )}
            <div className="hero-note">
              <ShieldCheck size={16} />
              <span>One verse. Chosen for you. Yours for the year.</span>
            </div>
          </div>
          {assignment && (
            <section className="home-assigned-verse" aria-label="Your 2027 verse">
              <BibleVerseCard ref={card} assignment={assignment} language={assignedLanguage} />
              <p><LockKeyhole size={13} /> {languages.find((l) => l.code === assignedLanguage)?.label} · Your verse for 2027</p>
            </section>
          )}
        </div>
        <div className="hero-caption">
          <span>OUR CHURCH. OUR FAMILY.</span>
          <p>A new year, anchored in His promises.</p>
        </div>
        <span className="vertical-label">
          FULL GOSPEL ASSEMBLY INTERNATIONAL MINISTRIES
        </span>
      </section>
      {shareOpen && assignment && translation && <ShareVerseDialog card={card}
        filename={`FGAIM-2027-${assignment.verse_id}-${assignedLanguage}`}
        text={`${translation.full_text}\n— ${translation.reference || assignment.reference_snapshot}\nFGAIM · 2027\n${location.origin}`}
        onClose={() => setShareOpen(false)} />}
    </>
  );
}
function Notice({
  children,
  error = false,
}: {
  children: ReactNode;
  error?: boolean;
}) {
  return (
    <div
      role={error ? "alert" : "status"}
      className={error ? "notice error" : "notice"}
    >
      {children}
    </div>
  );
}
function Login() {
  const { user, language } = useAuth();
  const [mode, setMode] = useState<"login" | "register" | "forgot" | "reset">(
    new URLSearchParams(window.location.search).has("reset")
      ? "reset"
      : "login",
  );
  const [show, setShow] = useState(false),
    [busy, setBusy] = useState(false),
    [message, setMessage] = useState(""),
    [error, setError] = useState(() => {
      const hash = new URLSearchParams(window.location.hash.slice(1));
      const query = new URLSearchParams(window.location.search);
      return hash.get("error_description") || query.get("error_description") || "";
    });
  const nav = useNavigate();
  async function signInWithProvider(provider: "google" | "facebook") {
    if (busy) return;
    setError("");
    setMessage("");
    if (!supabase) {
      setError("Member sign-in is not connected yet. Please contact the church office.");
      return;
    }
    setBusy(true);
    try {
      const { error } = await supabase.auth.signInWithOAuth({
        provider,
        options: { redirectTo: `${window.location.origin}/login` },
      });
      if (error) throw error;
    } catch (e) {
      setError(errorMessage(e));
      setBusy(false);
    }
  }
  async function submit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setError("");
    setMessage("");
    if (!supabase) {
      setError(
        "Member sign-in is not connected yet. Please contact the church office.",
      );
      return;
    }
    const form = new FormData(e.currentTarget),
      email = String(form.get("email") || "").trim(),
      password = String(form.get("password") || "");
    setBusy(true);
    try {
      if (mode === "register") {
        if (password !== form.get("confirm"))
          throw new Error("Passwords do not match.");
        if (password.length < 12)
          throw new Error("Use a password with at least 12 characters.");
        const { error } = await supabase.auth.signUp({
          email,
          password,
          options: {
            emailRedirectTo: `${location.origin}/my-verse`,
            data: {
              first_name: String(form.get("first_name")).trim(),
              last_name: String(form.get("last_name")).trim(),
              preferred_language: storedLanguage(language),
            },
          },
        });
        if (error) throw error;
        setMessage(
          "Check your email to verify your account, then log in to receive your verse.",
        );
      } else if (mode === "forgot") {
        const { error } = await supabase.auth.resetPasswordForEmail(email, {
          redirectTo: `${location.origin}/login?reset=1`,
        });
        if (error) throw error;
        setMessage(
          "If an account exists for that email, you’ll receive a password reset link.",
        );
      } else if (mode === "reset") {
        if (password.length < 12)
          throw new Error("Use at least 12 characters.");
        const { error } = await supabase.auth.updateUser({ password });
        if (error) throw error;
        nav("/my-verse");
      } else {
        const { error } = await supabase.auth.signInWithPassword({
          email,
          password,
        });
        if (error) throw error;
        nav("/my-verse");
      }
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  }
  if (user && mode !== "reset") return <Navigate to="/my-verse" replace />;
  return (
    <main className="auth-page">
      <div className="auth-photo" />
      <div className="diagonals" />
      <div className="auth-heading">
        <div className="eyebrow">A NEW YEAR. A PERSONAL PROMISE.</div>
        <h1>
          {mode === "forgot"
            ? "A fresh start"
            : mode === "reset"
              ? "New password"
              : "Welcome"}
        </h1>
        <p className="tagline">NEW YEAR BIBLE VERSE 2027</p>
        <p>
          {mode === "register"
            ? "Join our church family and receive your verse."
            : mode === "forgot"
              ? "We’ll send you a link to reset your password."
              : mode === "reset"
                ? "Choose a secure password for your account."
                : "Log in to receive your unique Bible verse for the year."}
        </p>
      </div>
      <div className="auth-card">
        {(mode === "login" || mode === "register") && (
          <div className="form-tabs">
            <button
              className={mode === "login" ? "selected" : ""}
              onClick={() => {
                setMode("login");
                setError("");
                setMessage("");
              }}
            >
              Login
            </button>
            <button
              className={mode === "register" ? "selected" : ""}
              onClick={() => {
                setMode("register");
                setError("");
                setMessage("");
              }}
            >
              Create Account
            </button>
          </div>
        )}
        <form onSubmit={submit}>
          {mode === "register" && (
            <div className="name-fields">
              <label>
                First name
                <input
                  name="first_name"
                  autoComplete="given-name"
                  maxLength={80}
                  required
                />
              </label>
              <label>
                Last name
                <input
                  name="last_name"
                  autoComplete="family-name"
                  maxLength={80}
                  required
                />
              </label>
            </div>
          )}
          {mode !== "reset" && (
            <label>
              Email address
              <div className="input-icon">
                <Mail size={18} />
                <input
                  type="email"
                  name="email"
                  autoComplete="email"
                  placeholder="you@example.com"
                  required
                  maxLength={254}
                />
              </div>
            </label>
          )}
          {mode !== "forgot" && (
            <label>
              Password
              <div className="input-icon">
                <LockKeyhole size={18} />
                <input
                  name="password"
                  type={show ? "text" : "password"}
                  autoComplete={
                    mode === "login" ? "current-password" : "new-password"
                  }
                  placeholder={
                    mode === "register"
                      ? "At least 12 characters"
                      : "Enter your password"
                  }
                  minLength={mode === "login" ? 1 : 12}
                  required
                />
                <button
                  type="button"
                  aria-label={show ? "Hide password" : "Show password"}
                  onClick={() => setShow(!show)}
                >
                  {show ? <EyeOff size={18} /> : <Eye size={18} />}
                </button>
              </div>
            </label>
          )}
          {mode === "register" && (
            <label>
              Confirm password
              <input
                name="confirm"
                type={show ? "text" : "password"}
                autoComplete="new-password"
                required
                minLength={12}
              />
            </label>
          )}
          {mode === "login" && (
            <div className="form-options">
              <label className="checkbox">
                <input
                  type="checkbox"
                  defaultChecked={
                    localStorage.getItem("fgaim-remember") !== "false"
                  }
                  onChange={(e) => {
                    localStorage.setItem(
                      "fgaim-remember",
                      String(e.target.checked),
                    );
                  }}
                />
                Remember me
              </label>
              <button
                type="button"
                className="subtle-link"
                onClick={() => {
                  setMode("forgot");
                  setError("");
                }}
              >
                Forgot password?
              </button>
            </div>
          )}
          {error && <Notice error>{error}</Notice>}
          {message && <Notice>{message}</Notice>}
          <button className="button full" disabled={busy}>
            {busy
              ? "Please wait…"
              : mode === "register"
                ? "Create Account"
                : mode === "forgot"
                  ? "Send Reset Link"
                  : mode === "reset"
                    ? "Update Password"
                    : "Log In"}
            <ArrowRight size={17} />
          </button>
        </form>
        {(mode === "login" || mode === "register") && (
          <div className="social-sign-in">
            <div className="auth-divider"><span>or continue with</span></div>
            <button type="button" className="social-button google-button" disabled={busy} onClick={() => void signInWithProvider("google")}>
              <svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true">
                <path fill="#4285F4" d="M21.6 12.23c0-.71-.06-1.39-.18-2.05H12v3.88h5.38a4.6 4.6 0 0 1-2 3.02v2.51h3.24c1.9-1.75 2.98-4.33 2.98-7.36Z" />
                <path fill="#34A853" d="M12 22c2.7 0 4.96-.9 6.62-2.41l-3.24-2.51c-.9.6-2.05.96-3.38.96-2.6 0-4.81-1.76-5.6-4.12H3.06v2.59A10 10 0 0 0 12 22Z" />
                <path fill="#FBBC05" d="M6.4 13.92a6 6 0 0 1 0-3.84V7.49H3.06a10 10 0 0 0 0 9.02l3.34-2.59Z" />
                <path fill="#EA4335" d="M12 5.96c1.47 0 2.79.51 3.82 1.51l2.87-2.87A9.6 9.6 0 0 0 12 2a10 10 0 0 0-8.94 5.49l3.34 2.59c.79-2.36 3-4.12 5.6-4.12Z" />
              </svg>
              Login with Google
            </button>
            <button type="button" className="social-button facebook-button" disabled={busy} onClick={() => void signInWithProvider("facebook")}>
              <svg viewBox="0 0 24 24" width="20" height="20" fill="currentColor" aria-hidden="true">
                <path d="M24 12.073C24 5.405 18.627 0 12 0S0 5.405 0 12.073C0 18.1 4.388 23.095 10.125 24v-8.437H7.078v-3.49h3.047V9.413c0-3.027 1.792-4.699 4.533-4.699 1.312 0 2.686.236 2.686.236v2.971h-1.513c-1.491 0-1.956.931-1.956 1.887v2.265h3.328l-.532 3.49h-2.796V24C19.612 23.095 24 18.1 24 12.073Z" />
              </svg>
              Login with Facebook
            </button>
          </div>
        )}
        {(mode === "forgot" || mode === "reset") && (
          <button
            className="subtle-link back-login"
            onClick={() => setMode("login")}
          >
            Back to login
          </button>
        )}
        <div className="auth-language">
          <span>Your preferred language</span>
          <LanguageSelector large />
        </div>
        <p className="privacy-note">
          <LockKeyhole size={13} /> Your verse is personal. Your promise is
          lasting.
        </p>
      </div>
      <div className="auth-bottom">
        ONE VERSE. ONE YEAR. A LIFETIME OF FAITH.
      </div>
    </main>
  );
}
function ProtectedRoute({ children }: { children: ReactNode }) {
  const { user, loading } = useAuth();
  if (loading)
    return <main className="loading-page">Preparing your space…</main>;
  return user ? <>{children}</> : <Navigate to="/login" replace />;
}
function MyVerse() {
  const { language: preferredLanguage, profile } = useAuth();
  const [chosenLanguage, setChosenLanguage] = useState<Language | null>(null);
  const [shareOpen, setShareOpen] = useState(false);
  const [assignment, setAssignment] = useState<Assignment | null>(null),
    [busy, setBusy] = useState(true),
    [error, setError] = useState(""),
    [action, setAction] = useState(""),
    [exporting, setExporting] = useState(false);
  const drawing = useRef(false);
  const card = useRef<HTMLDivElement>(null);
  const language = normalizeLanguage(assignment?.language_code) || chosenLanguage || preferredLanguage;
  const translation = getTranslation(assignment, language);
  async function load() {
    setBusy(true);
    setError("");
    try {
      // Reading the member's existing assignment must never create one.
      const { data, error } = await supabase!.from("verse_assignments")
        .select("*").eq("year", 2027).maybeSingle();
      if (error) throw error;
      setAssignment(data);
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  }
  useEffect(() => {
    void load();
  }, []);
  async function draw() {
    if (!chosenLanguage || drawing.current || assignment) return;
    drawing.current = true;
    setBusy(true);
    setError("");
    try {
      const { data, error } = await supabase!.rpc("assign_verse_2027", { chosen_language: chosenLanguage });
      if (error) throw error;
      setAssignment(data);
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      drawing.current = false;
      setBusy(false);
    }
  }
  async function imageFile() {
    if (!card.current) throw new Error("Your verse is still loading.");
    return exportVerseCard(
      card.current,
      `FGAIM-2027-${assignment!.verse_id}-${language}.png`,
    );
  }
  function downloadCard(file: File) {
    const url = URL.createObjectURL(file);
    const a = document.createElement("a");
    a.href = url;
    a.download = file.name;
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 2000);
  }
  async function act() {
    setExporting(true);
    setAction("");
    try {
      const file = await imageFile();
      downloadCard(file);
      setAction("Your verse card has been downloaded.");
    } catch (e) {
      if (!(e instanceof DOMException && e.name === "AbortError"))
        setAction(errorMessage(e));
    } finally {
      setExporting(false);
    }
  }
  return (
    <main className="verse-page">
      <div className="diagonals" />
      <div className="page-heading">
        <div className="eyebrow">
          A PROMISE FOR YOUR JOURNEY
          {profile?.first_name ? `, ${profile.first_name.toUpperCase()}` : ""}
        </div>
        <h1>
          Your Bible Verse for <em>2027</em>
        </h1>
        <p>
          Let this verse guide, encourage, and remind you
          <br className="desktop-break" /> of God’s promises throughout the
          year.
        </p>
      </div>
      <div className="verse-stage">
        {busy ? (
          <div className="card-loading">
            <BookOpen />
            <h2>{drawing.current ? "Drawing your verse…" : "Loading your verse…"}</h2>
            <p>A promise for the year ahead.</p>
          </div>
        ) : error && !chosenLanguage ? (
          <div className="card-loading">
            <Notice error>{error}</Notice>
            <button className="button" onClick={() => void load()}>
              Try Again
            </button>
          </div>
        ) : assignment ? (
            <>
              <BibleVerseCard
                ref={card}
                assignment={assignment}
                language={language}
              />
              <div className="assignment-note">
                <LockKeyhole size={13} /> {languages.find((l) => l.code === language)?.label} · Your verse and language for 2027. Always yours.
              </div>
              <div className="card-actions" aria-label="Verse card actions">
                <button
                  className="button"
                  disabled={exporting || !translation}
                  onClick={() => { setAction(""); setShareOpen(true); }}
                >
                  <Share2 size={17} /> Share
                </button>
                <button
                  className="button outline"
                  disabled={exporting || !translation}
                  onClick={() => void act()}
                >
                  <Download size={18} /> {exporting ? "Preparing…" : "Download"}
                </button>
                <button
                  className="print-button"
                  aria-label="Print verse card"
                  disabled={exporting || !translation}
                  onClick={() => window.print()}
                >
                  <Printer size={19} />
                </button>
              </div>
              {action && <Notice>{action}</Notice>}
              {shareOpen && <ShareVerseDialog card={card}
                filename={`FGAIM-2027-${assignment.verse_id}-${language}`}
                text={`${translation!.full_text}\n— ${translation!.reference || assignment.reference_snapshot}\nFGAIM · 2027\n${location.origin}`}
                onClose={() => setShareOpen(false)} />}
            </>
        ) : (
          <form className="language-choice" onSubmit={(event) => { event.preventDefault(); void draw(); }}>
            <h2>Choose your verse language</h2>
            <p>You can draw only once for 2027. Your language and verse will stay the same after you draw.</p>
            <fieldset>
              <legend>Bible language</legend>
              {languages.map((option) => (
                <label key={option.code} className={chosenLanguage === option.code ? "chosen" : ""}>
                  <input type="radio" name="verse-language" value={option.code}
                    checked={chosenLanguage === option.code} onChange={() => { setChosenLanguage(option.code); setError(""); }} required />
                  <span lang={option.htmlLang}>{option.label}</span>
                </label>
              ))}
            </fieldset>
            {error && <Notice error>{error}</Notice>}
            <button className="button" type="submit" disabled={!chosenLanguage}>Draw my verse <ArrowRight size={17} /></button>
          </form>
        )}
      </div>
    </main>
  );
}
function SharedVerse() {
  const params = new URLSearchParams(useLocation().search);
  const language = normalizeLanguage(params.get("language"));
  const text = params.get("text") || "";
  const highlight = params.get("highlight") || "";
  const reference = params.get("reference") || "";
  const source = params.get("source") || "";
  if (
    !languages.some((l) => l.code === language) ||
    !text.trim() || text.length > 20000 || !highlight.trim() || highlight.length > 200 ||
    !reference.trim() || !source.trim()
  ) {
    return <main className="simple-page"><h1>Verse link unavailable</h1><p>This shared verse link is incomplete.</p><Link className="button" to="/">Return home</Link></main>;
  }
  const assignment: Assignment = {
    id: "shared", verse_id: "shared", year: 2027,
    reference_snapshot: reference,
    translations_snapshot: { [language!]: {
      full_text: text, highlighted_phrase: highlight,
      reference, translation_source: source,
    } },
  };
  return (
    <main className="verse-page">
      <div className="page-heading"><h1>A Bible Verse for <em>2027</em></h1><p>Shared with you</p></div>
      <div className="verse-stage">
        <BibleVerseCard assignment={assignment} language={language as Language} />
        <Link className="button" to="/">Get your verse for 2027</Link>
      </div>
    </main>
  );
}
function Profile() {
  const { profile, refresh } = useAuth();
  const [msg, setMsg] = useState("");
  async function save(e: FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const f = new FormData(e.currentTarget);
    const { error } = await supabase!
      .from("profiles")
      .update({
        first_name: String(f.get("first_name")).trim(),
        last_name: String(f.get("last_name")).trim(),
      })
      .eq("id", (await supabase!.auth.getUser()).data.user!.id);
    setMsg(error ? error.message : "Your profile has been updated.");
    if (!error) await refresh();
  }
  return (
    <main className="simple-page">
      <div className="eyebrow">YOUR CHURCH FAMILY</div>
      <h1>Your profile</h1>
      <form className="auth-card" onSubmit={save}>
        <label>
          First name
          <input
            name="first_name"
            defaultValue={profile?.first_name}
            required
            maxLength={80}
          />
        </label>
        <label>
          Last name
          <input
            name="last_name"
            defaultValue={profile?.last_name}
            required
            maxLength={80}
          />
        </label>
        <label>
          Email address
          <input value={profile?.email || ""} disabled />
        </label>
        <button className="button full">
          Save Profile <Check size={16} />
        </button>
        {msg && <Notice>{msg}</Notice>}
      </form>
    </main>
  );
}
function Admin() {
  const previewDialog = useRef<HTMLDialogElement>(null);
  const [allowed, setAllowed] = useState<boolean | null>(null),
    [stats, setStats] = useState<Record<string, number>>({}),
    [verses, setVerses] = useState<any[]>([]),
    [message, setMessage] = useState(""),
    [sample, setSample] = useState<Assignment>(preview),
    [lang, setLang] = useState<Language>("en");
  async function refresh() {
    const s = await supabase!.rpc("admin_stats");
    if (s.error) throw s.error;
    setStats(s.data);
    const v = await supabase!.rpc("admin_catalog");
    if (v.error) throw v.error;
    setVerses(v.data || []);
  }
  useEffect(() => {
    supabase!.rpc("is_admin").then(async ({ data }) => {
      setAllowed(data === true);
      if (data)
        try {
          await refresh();
        } catch (e) {
          setMessage(errorMessage(e));
        }
    });
  }, []);
  async function upload(file?: File) {
    if (!file) return;
    try {
      const text = await file.text();
      let records;
      if (file.name.endsWith(".json")) records = JSON.parse(text);
      else {
        const result = Papa.parse(text, { header: true, skipEmptyLines: true });
        if (result.errors.length) throw new Error(result.errors[0].message);
        records = result.data;
      }
      const { data, error } = await supabase!.rpc("admin_import_verses", {
        records,
      });
      if (error) throw error;
      setMessage(
        `Imported ${data} verses. Review and activate them when ready.`,
      );
      await refresh();
    } catch (e) {
      setMessage(errorMessage(e));
    }
  }
  async function toggle(id: string, active: boolean) {
    const { error } = await supabase!.rpc("admin_set_active", {
      verse_key: id,
      enabled: !active,
    });
    setMessage(
      error
        ? error.message
        : "Catalog updated. Existing member assignments are preserved.",
    );
    if (!error) await refresh();
  }
  if (allowed === null)
    return <main className="loading-page">Checking administrator access…</main>;
  if (!allowed)
    return (
      <main className="simple-page">
        <ShieldCheck />
        <h1>Administrator access required</h1>
        <p>This area is reserved for authorized church administrators.</p>
        <Link className="button" to="/my-verse">
          Return to My Verse
        </Link>
      </main>
    );
  return (
    <main className="admin-page">
      <div className="eyebrow">FGAIM · CHURCH ADMINISTRATION</div>
      <h1>A year in His Word</h1>
      <div className="stats">
        {Object.entries(stats).map(([key, value]) => (
          <div key={key}>
            <span>{key.replaceAll("_", " ")}</span>
            <strong>{value}</strong>
          </div>
        ))}
      </div>
      <section className="admin-panel">
        <h2>Verse catalog</h2>
        <p>
          Upload each language’s approved verse list separately. English,
          Myanmar, and Zomi can have different references and excerpts.
          Use a short emphasis title for the headline; it can summarize the verse.
          Assigned cards remain unchanged.
        </p>
        <label className="button upload">
          <Upload size={18} />
          Import CSV or JSON
          <input
            type="file"
            accept=".json,.csv"
            onChange={(e) => void upload(e.target.files?.[0])}
          />
        </label>
        <a className="text-link" href="/verse-import-template.json" download>
          Download import template <Download size={15} />
        </a>
        {message && <Notice>{message}</Notice>}
        <div className="table-scroll">
          <table>
            <thead>
              <tr>
                <th>Reference</th>
                <th>Language</th>
                <th>Verse ID</th>
                <th>Assigned</th>
                <th>Status</th>
                <th>Preview</th>
              </tr>
            </thead>
            <tbody>
              {verses.map((v) => (
                <tr key={v.id}>
                  <td>{v.reference}</td>
                  <td>{languages.find((l) => l.code === v.language)?.label || "Retired merged list"}</td>
                  <td>{v.id}</td>
                  <td>{v.assigned_count}</td>
                  <td>
                    <button
                      className="status-button"
                      disabled={!v.language}
                      onClick={() => void toggle(v.id, v.active)}
                    >
                      {!v.language ? "Retired" : v.active ? "Active" : "Inactive"}
                    </button>
                  </td>
                  <td>
                    <button
                      className="subtle-link"
                      onClick={() => {
                        setLang(normalizeLanguage(v.language) || "en");
                        setSample({
                          id: "preview",
                          verse_id: v.id,
                          reference_snapshot: v.reference,
                          year: 2027,
                          language_code: normalizeLanguage(v.language) || undefined,
                          translations_snapshot: v.translations,
                        });
                        previewDialog.current?.showModal();
                      }}
                    >
                      Preview
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          {!verses.length && (
            <p>
              No verses uploaded yet. Begin with your approved translation
              catalog.
            </p>
          )}
        </div>
      </section>
      <dialog
        ref={previewDialog}
        className="admin-preview admin-preview-dialog"
        aria-labelledby="admin-preview-title"
      >
        <div className="admin-preview-heading">
          <h2 id="admin-preview-title">Card preview · {sample.reference_snapshot}</h2>
          <form method="dialog">
            <button className="print-button" aria-label="Close preview">
              <X size={20} />
            </button>
          </form>
        </div>
        <div className="language-tabs">
          {languages.filter((l) => !sample.language_code || l.code === sample.language_code).map((l) => (
            <button
              key={l.code}
              className={lang === l.code ? "selected" : ""}
              onClick={() => setLang(l.code)}
            >
              {l.label}
            </button>
          ))}
        </div>
        <BibleVerseCard assignment={sample} language={lang} preview />
      </dialog>
    </main>
  );
}
function Preview() {
  return (
    <main className="verse-page">
      <div className="page-heading">
        <div className="eyebrow">
          DESIGN PREVIEW · NO VERSE HAS BEEN ASSIGNED
        </div>
        <h1>
          A promise for <em>2027</em>
        </h1>
        <p>A look at the card you can carry throughout the year.</p>
      </div>
      <div className="verse-stage">
        <BibleVerseCard assignment={preview} language="en" preview />
        <Link className="button" to="/login">
          Receive Your Own Verse <ArrowRight size={16} />
        </Link>
      </div>
    </main>
  );
}
export default function App() {
  return (
    <>
      <Navbar />
      <div className="app-content">
        <Routes>
          <Route path="/" element={<Home />} />
          <Route path="/login" element={<Login />} />
          <Route
            path="/my-verse"
            element={
              <ProtectedRoute>
                <MyVerse />
              </ProtectedRoute>
            }
          />
          <Route
            path="/profile"
            element={
              <ProtectedRoute>
                <Profile />
              </ProtectedRoute>
            }
          />
          <Route
            path="/admin"
            element={
              <ProtectedRoute>
                <Admin />
              </ProtectedRoute>
            }
          />
          <Route path="/preview" element={<Preview />} />
          <Route path="/shared-verse" element={<SharedVerse />} />
          <Route
            path="*"
            element={
              <main className="simple-page">
                <h1>A little off the path.</h1>
                <Link className="button" to="/">
                  Return Home <ArrowRight size={18} />
                </Link>
              </main>
            }
          />
        </Routes>
      </div>
      <Footer />
      {!configured && (
        <div className="setup-badge">
          <span /> Preview · Member services awaiting setup
        </div>
      )}
    </>
  );
}
