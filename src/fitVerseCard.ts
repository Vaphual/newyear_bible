// Fit complete verse text inside a card whose dimensions are set by CSS.
export function fitVerseCard(card: HTMLElement): boolean {
    const content = card.querySelector<HTMLElement>('.verse-content');
    const promise = card.querySelector<HTMLElement>('.promise');
    const scripture = card.querySelector<HTMLElement>('.scripture');
    if (!content || !promise || !scripture) return false;
    const myanmar = card.classList.contains('myanmar');
    function resize(scale: number) {
        promise!.style.fontSize = `${(myanmar ? 25 : 48) * scale}px`;
        scripture!.style.fontSize = `${(myanmar ? 20 : 26) * scale}px`;
    }
    function fits() {
        const bounds = content!.getBoundingClientRect();
        return Array.from(content!.children).every((child) => {
            const rect = child.getBoundingClientRect();
            return rect.top >= bounds.top + 8 && rect.bottom <= bounds.bottom - 8
                && rect.left >= bounds.left - 1 && rect.right <= bounds.right + 1
                && child.scrollWidth <= child.clientWidth + 1;
        });
    }
    resize(1);
    if (!fits()) {
        let small = 0.15;
        let large = 1;
        resize(small);
        if (!fits()) return false;
        for (let step = 0; step < 12; step++) {
            const scale = (small + large) / 2;
            resize(scale);
            if (fits()) small = scale;
            else large = scale;
        }
        resize(small);
    }
    return true;
}
