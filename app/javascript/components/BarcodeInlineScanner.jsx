import React, {useRef} from 'react';

import SeedBarcodeScanner, {canScanBarcode} from './SeedBarcodeScanner';

export default function BarcodeInlineScanner({locale = 'en'}) {
  const container = useRef(null);
  if (!canScanBarcode()) return null;

  function onDetected(barcode) {
    const input = container.current.closest('form').querySelector('input[name="seed[barcode]"]');
    input.value = barcode;
    input.dispatchEvent(new Event('input', {bubbles: true}));
  }

  return <div ref={container}><SeedBarcodeScanner onDetected={onDetected} compactOnMobile locale={locale} /></div>;
}
