import { forwardRef, useImperativeHandle, useLayoutEffect, useRef } from "react";
import { getTranslation, storedLanguage, type Assignment, type Language } from "../lib";
import { fitVerseCard } from "../fitVerseCard";
export const BibleVerseCard = forwardRef<
  HTMLDivElement,
  { assignment: Assignment; language: Language; preview?: boolean }
>(({ assignment, language, preview }, ref) => {
  const t = getTranslation(assignment, language);
  const card = useRef<HTMLDivElement>(null);
  useImperativeHandle(ref, () => card.current!, []);
  useLayoutEffect(() => {
    const element = card.current;
    if (!element || !t) return;
    let live = true;
    const fit = () => { if (live) fitVerseCard(element); };
    fit();
    const observer = new ResizeObserver(fit);
    observer.observe(element);
    void document.fonts.ready.then(fit);
    document.fonts.addEventListener("loadingdone", fit);
    return () => {
      live = false;
      observer.disconnect();
      document.fonts.removeEventListener("loadingdone", fit);
    };
  }, [t, language]);
  return (
    <div
      ref={card}
      className={`verse-card portrait-card ${language === "mm" ? "myanmar" : ""}`}
      lang={storedLanguage(language)}
    >
      <img className="verse-card-art" src="/assets/verse-paper-watercolor.jpg" alt="" aria-hidden="true" />
      <div className="card-inner">
        {t ? (
          <div className="verse-content">
            <div className="headline-section">
              <div className="promise">{t.highlighted_phrase}</div>
            </div>
            <i className="gold-line" />
            <div className="scripture-section">
              <p className="scripture">“{t.full_text}”</p>
            </div>
            <span className="reference">
              {t.reference || assignment.reference_snapshot}
            </span>
          </div>
        ) : (
          <div className="verse-content">
            <h2>Translation coming soon</h2>
            <p>
              This translation has not yet been approved by the church. Your
              assigned verse stays the same.
            </p>
          </div>
        )}
        <div className="card-bottom">
          <img src="/assets/fgaim-logo-original.png" alt="FGAIM church" />
          <span className="card-footer-brand">FGAIM · 2027</span>
          {preview && <small>DESIGN PREVIEW</small>}
        </div>
      </div>
    </div>
  );
});
