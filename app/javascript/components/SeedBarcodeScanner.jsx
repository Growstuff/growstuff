import React, {useEffect, useLayoutEffect, useRef, useState} from 'react';

const GTIN_PATTERN = /^[0-9]{12,13}$/;

// The upstream component requires these APIs and currently detects EAN-13.
export function canScanBarcode() {
  return typeof globalThis.BarcodeDetector === 'function' &&
    typeof navigator !== 'undefined' &&
    typeof navigator.mediaDevices?.getUserMedia === 'function' &&
    typeof navigator.permissions?.query === 'function' &&
    globalThis.isSecureContext !== false;
}

export default function SeedBarcodeScanner({onDetected, compactOnMobile = false, locale = 'en'}) {
  const scanner = useRef(null);
  const [ready, setReady] = useState(false);
  const [error, setError] = useState('');

  useEffect(() => {
    let mounted = true;
    import('@openfoodfacts/openfoodfacts-webcomponents')
      .then(async ({setLocale}) => {
        try {
          await setLocale(locale || 'en');
        } catch (_) {
          await setLocale('en');
        }
        if (mounted) setReady(true);
      })
      .catch(() => { if (mounted) setError('Could not load the barcode scanner. You can enter the barcode manually.'); });
    return () => { mounted = false; };
  }, [locale]);

  useLayoutEffect(() => {
    if (!ready) return undefined;
    const element = scanner.current;
    function onState(event) {
      const {state, barcode} = event.detail || {};
      if (state === 'detected') {
        if (GTIN_PATTERN.test(barcode)) onDetected(barcode);
        else setError('Only 12- or 13-digit barcodes can be used here. Please enter the barcode manually.');
      } else if (state === 'detector-not-available' || state === 'no-permission') {
        setError('Camera scanning is unavailable. You can enter the barcode manually.');
      }
    }
    element.addEventListener('barcode-scanner-state', onState);
    return () => element.removeEventListener('barcode-scanner-state', onState);
  }, [ready, onDetected]);

  useEffect(() => {
    if (!ready || !compactOnMobile || !window.matchMedia) return undefined;
    const media = window.matchMedia('(max-width: 767px)');
    const resize = () => {
      scanner.current.wrapperStyle = {height: media.matches ? '150px' : '300px', width: '100%', 'max-width': '100%'};
    };
    resize();
    media.addEventListener('change', resize);
    return () => media.removeEventListener('change', resize);
  }, [ready, compactOnMobile]);

  return (
    <div className="mt-2">
      {error && <p role="alert">{error}</p>}
      {!error && !ready && <p role="status">Loading scanner…</p>}
      {!error && ready && <barcode-scanner ref={scanner}>{(!locale || locale === 'en') && <span slot="message-before-scanning">{compactOnMobile ? 'Tap to scan' : 'Tap to scan the barcode on your seed packet'}</span>}</barcode-scanner>}
    </div>
  );
}
