import { toBlob } from 'html-to-image';
export async function exportVerseCard(element: HTMLElement, filename: string): Promise<File> {
    await document.fonts.ready;
    const blob = await toBlob(element, { pixelRatio: 3, cacheBust: true });
    if (!blob) throw new Error('Could not create your card. Please try again.');
    return new File([blob], filename, { type: 'image/png' });
}
