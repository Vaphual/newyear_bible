// Size each text block within its own reserved area, with room for font glyphs.
export function fitVerseCard(card: HTMLElement): boolean {
    const myanmar = card.classList.contains('myanmar');
    function fit(selector: string, sectionSelector: string, maximum: number) {
        const text = card.querySelector<HTMLElement>(selector);
        const section = card.querySelector<HTMLElement>(sectionSelector);
        if (!text || !section) return false;
        function fits() {
            const bounds = section!.getBoundingClientRect();
            const rect = text!.getBoundingClientRect();
            return rect.top >= bounds.top + 6 && rect.bottom <= bounds.bottom - 6
                && rect.left >= bounds.left + 3 && rect.right <= bounds.right - 3
                && text!.scrollWidth <= text!.clientWidth + 1
                // Myanmar combining marks can extend beyond the line box;
                // check them against the padded section, not a rounded line height.
                && text!.scrollHeight <= section!.clientHeight - 12;
        }
        text.style.fontSize = `${maximum}px`;
        if (fits()) return true;
        let small = maximum * 0.15;
        let large = maximum;
        text.style.fontSize = `${small}px`;
        if (!fits()) return false;
        for (let step = 0; step < 12; step++) {
            const size = (small + large) / 2;
            text.style.fontSize = `${size}px`;
            if (fits()) small = size;
            else large = size;
        }
        // Leave extra space for platform differences in cursive/Burmese metrics.
        text.style.fontSize = `${small * 0.96}px`;
        return fits();
    }
    const headlineFits = fit('.promise', '.headline-section', myanmar ? 22 : 36);
    const verseFits = fit('.scripture', '.scripture-section', myanmar ? 20 : 26);
    return headlineFits && verseFits;
}
