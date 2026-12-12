import { toBlob } from 'html-to-image';

const CARD_WIDTH = 360;
const CARD_HEIGHT = 640;

// Lay out a separate portrait card so exports never depend on the screen size.
export async function preparePortraitCard(element: HTMLElement): Promise<HTMLElement> {
    const portrait = element.cloneNode(true) as HTMLElement;
    portrait.classList.add('export-portrait');
    portrait.setAttribute('aria-hidden', 'true');
    Object.assign(portrait.style, {
        position: 'fixed', left: '-10000px', top: '0', margin: '0',
        width: `${CARD_WIDTH}px`, height: `${CARD_HEIGHT}px`,
        minHeight: '0', maxWidth: 'none', aspectRatio: '9 / 16',
        animation: 'none', transition: 'none', transform: 'none', opacity: '1',
        pointerEvents: 'none',
    });
    document.body.appendChild(portrait);
    try {
        // Force layout before waiting, so fonts needed by the clone are loaded too.
        void portrait.offsetHeight;
        await document.fonts.ready;
        const content = portrait.querySelector<HTMLElement>('.verse-content');
        const promise = portrait.querySelector<HTMLElement>('.promise');
        const scripture = portrait.querySelector<HTMLElement>('.scripture');
        if (!content || !promise || !scripture) throw new Error('Your verse is still loading.');
        const myanmar = portrait.classList.contains('myanmar');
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
            if (!fits()) throw new Error('This verse is too long to fit the portrait card. Please contact the church administrator.');
            for (let step = 0; step < 12; step++) {
                const scale = (small + large) / 2;
                resize(scale);
                if (fits()) small = scale;
                else large = scale;
            }
            resize(small);
        }
        return portrait;
    } catch (error) {
        portrait.remove();
        throw error;
    }
}

export async function exportVerseCard(element: HTMLElement, filename: string): Promise<File> {
    const portrait = await preparePortraitCard(element);
    try {
        const blob = await toBlob(portrait, {
            width: CARD_WIDTH, height: CARD_HEIGHT, pixelRatio: 3, cacheBust: true,
            // Reset logical offsets too: Chromium copies offscreen inset-inline
            // values into the SVG, which otherwise renders outside the PNG.
            style: { position: 'relative', inset: '0 auto auto 0', insetInline: '0 auto', insetBlock: '0 auto' },
        });
        if (!blob) throw new Error('Could not create your card. Please try again.');
        return new File([blob], filename, { type: 'image/png' });
    } finally {
        portrait.remove();
    }
}
