import { useEffect, useRef, useState, type RefObject } from 'react';
import { Download, Share2, X } from 'lucide-react';
import { cardFormats, exportVerseCard, type CardFormat } from '../export';
import { errorMessage } from '../lib';

export function ShareVerseDialog({ card, filename, text, onClose }: {
    card: RefObject<HTMLDivElement | null>;
    filename: string;
    text: string;
    onClose: () => void;
}) {
    const dialog = useRef<HTMLDialogElement>(null);
    const [format, setFormat] = useState<CardFormat>('story');
    const [prepared, setPrepared] = useState<{ file: File; url: string; format: CardFormat } | null>(null);
    const [error, setError] = useState('');
    const [status, setStatus] = useState('');
    const [sharing, setSharing] = useState(false);
    const [retry, setRetry] = useState(0);
    const ready = prepared?.format === format ? prepared : null;
    const supportsFiles = !!ready && !!navigator.share && !!navigator.canShare?.({ files: [ready.file] });

    useEffect(() => {
        dialog.current?.showModal();
    }, []);
    useEffect(() => {
        let live = true;
        let url: string | undefined;
        setError('');
        setStatus('');
        setPrepared(null);
        if (card.current) void exportVerseCard(card.current, `${filename}-${format}.png`, format)
            .then(file => {
                if (!live) return;
                url = URL.createObjectURL(file);
                setPrepared({ file, url, format });
            }).catch(error => { if (live) setError(errorMessage(error)); });
        return () => { live = false; if (url) URL.revokeObjectURL(url); };
    }, [card, filename, format, retry]);

    async function share() {
        if (!ready || sharing) return;
        setSharing(true);
        setError('');
        setStatus('');
        try {
            // The PNG is already prepared: invoke share directly from this click.
            if (supportsFiles) {
                await navigator.share({ files: [ready.file], title: 'My Bible Verse for 2027' });
                setStatus('Your card is ready to share.');
            } else {
                await navigator.clipboard.writeText(text);
                setStatus('Verse and website link copied. You can also download the card.');
            }
        } catch (error) {
            if (!(error instanceof DOMException && error.name === 'AbortError')) setError(errorMessage(error));
        } finally { setSharing(false); }
    }
    function download() {
        if (!ready) return;
        const link = document.createElement('a');
        link.href = ready.url;
        link.download = ready.file.name;
        link.click();
    }
    return <dialog ref={dialog} className="verse-share-dialog" aria-labelledby="share-verse-title"
        onCancel={event => { if (sharing) event.preventDefault(); }} onClose={onClose}>
        <div className="share-dialog-heading">
            <h2 id="share-verse-title">Share your verse</h2>
            <button type="button" className="share-close" aria-label="Close sharing" disabled={sharing} onClick={() => dialog.current?.close()}><X size={20} /></button>
        </div>
        <p>Choose a card size, then select an app to share it.</p>
        <fieldset className="share-formats" disabled={sharing}>
            <legend>Card format</legend>
            {Object.entries(cardFormats).map(([key, option]) => <label key={key} className={format === key ? 'chosen' : ''}>
                <input type="radio" name="share-format" value={key} checked={format === key} onChange={() => setFormat(key as CardFormat)} />
                <span>{option.label}<small>{option.ratio}</small></span>
            </label>)}
        </fieldset>
        <div className="share-image-preview" aria-busy={!ready && !error}>
            {ready ? <img src={ready.url} alt={`${cardFormats[format].label} verse card preview`} /> : <p>{error ? 'Preview unavailable' : 'Preparing your card…'}</p>}
        </div>
        <p className="share-size">{cardFormats[format].outputWidth} × {cardFormats[format].outputHeight} pixels</p>
        {ready && !supportsFiles && <p>Your browser can copy the verse and link. Download the image to post it.</p>}
        {error && <div role="alert" className="share-error">{error} <button type="button" className="text-link" disabled={sharing} onClick={() => setRetry(value => value + 1)}>Try again</button></div>}
        {status && <p role="status">{status}</p>}
        <div className="share-dialog-actions">
            <button type="button" className="button" disabled={!ready || sharing} onClick={() => void share()}><Share2 size={17} />{sharing ? 'Sharing…' : supportsFiles ? 'Share image' : 'Copy verse & link'}</button>
            <button type="button" className="button outline" disabled={!ready || sharing} onClick={download}><Download size={17} />Download image</button>
        </div>
    </dialog>;
}
