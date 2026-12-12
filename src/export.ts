import { toBlob } from 'html-to-image';
import { fitVerseCard } from './fitVerseCard';

export const cardFormats = {
    story: { label: 'Story', ratio: '9:16', width: 360, height: 640, outputWidth: 1080, outputHeight: 1920 },
    feed: { label: 'Portrait feed', ratio: '4:5', width: 432, height: 540, outputWidth: 1080, outputHeight: 1350 },
    square: { label: 'Square', ratio: '1:1', width: 480, height: 480, outputWidth: 1080, outputHeight: 1080 },
} as const;
export type CardFormat = keyof typeof cardFormats;

// Lay out a separate portrait card so exports never depend on the screen size.
export async function preparePortraitCard(element: HTMLElement, format: CardFormat = 'story'): Promise<HTMLElement> {
    const { width, height } = cardFormats[format];
    const portrait = element.cloneNode(true) as HTMLElement;
    portrait.classList.add('portrait-card', 'export-portrait');
    portrait.dataset.exportFormat = format;
    portrait.setAttribute('aria-hidden', 'true');
    Object.assign(portrait.style, {
        position: 'fixed', left: '-10000px', top: '0', margin: '0',
        width: `${width}px`, height: `${height}px`,
        minHeight: '0', maxWidth: 'none', aspectRatio: `${width} / ${height}`,
        animation: 'none', transition: 'none', transform: 'none', opacity: '1',
        pointerEvents: 'none',
    });
    document.body.appendChild(portrait);
    try {
        // Force layout before waiting, so fonts needed by the clone are loaded too.
        void portrait.offsetHeight;
        await document.fonts.ready;
        if (!fitVerseCard(portrait)) throw new Error('This verse is too long to fit this card format. Please contact the church administrator.');
        return portrait;
    } catch (error) {
        portrait.remove();
        throw error;
    }
}

export async function exportVerseCard(element: HTMLElement, filename: string, format: CardFormat = 'story'): Promise<File> {
    const { width, height, outputWidth, outputHeight } = cardFormats[format];
    const portrait = await preparePortraitCard(element, format);
    try {
        const blob = await toBlob(portrait, {
            width, height, canvasWidth: outputWidth, canvasHeight: outputHeight,
            pixelRatio: 1, cacheBust: true,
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
