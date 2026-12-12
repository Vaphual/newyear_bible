import { toBlob } from 'html-to-image';
import { fitVerseCard } from './fitVerseCard';

const CARD_WIDTH = 360;
const CARD_HEIGHT = 640;

// Lay out a separate portrait card so exports never depend on the screen size.
export async function preparePortraitCard(element: HTMLElement): Promise<HTMLElement> {
    const portrait = element.cloneNode(true) as HTMLElement;
    portrait.classList.add('portrait-card', 'export-portrait');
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
        if (!fitVerseCard(portrait)) throw new Error('This verse is too long to fit the portrait card. Please contact the church administrator.');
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
