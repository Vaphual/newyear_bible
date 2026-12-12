import { forwardRef, useImperativeHandle, useLayoutEffect, useRef } from "react";
import type { Assignment, Language } from "../lib";
import { fitVerseCard } from "../fitVerseCard";
export const BibleVerseCard = forwardRef<
  HTMLDivElement,
  { assignment: Assignment; language: Language; preview?: boolean }
>(({ assignment, language, preview }, ref) => {
  const t = assignment.translations_snapshot[language];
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
      className={`verse-card portrait-card ${language === "my" ? "myanmar" : ""}`}
      lang={language === "my" ? "my" : language === "zom" ? "zom" : "en"}
    >
      <div className="card-inner">
        <div className="card-top">
          <span>HIS WORD. YOUR YEAR.</span>
          <span>2027</span>
        </div>
        {t ? (
          <div className="verse-content">
            <span className="verse-intro">A promise to carry with you</span>
            <div className="headline-section">
              <div className="promise">{t.highlighted_phrase}</div>
            </div>
            <div className="scripture-section">
              <p className="scripture">“{t.full_text}”</p>
            </div>
            <span className="reference">
              {t.reference || assignment.reference_snapshot}
            </span>
            <i className="gold-line" />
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
          <span>FGAIM.2027</span>
          <span>{preview ? "DESIGN PREVIEW" : "FAITH FOR THE JOURNEY"}</span>
        </div>
      </div>
    </div>
  );
});
