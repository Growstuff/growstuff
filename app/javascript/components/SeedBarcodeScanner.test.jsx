import {fireEvent, render, waitFor} from '@testing-library/react';
import {describe, expect, it, vi} from 'vitest';

const {setLocale} = vi.hoisted(() => ({setLocale: vi.fn(async () => {})}));
vi.mock('@openfoodfacts/openfoodfacts-webcomponents', () => ({setLocale}));

import SeedBarcodeScanner from './SeedBarcodeScanner';

describe('SeedBarcodeScanner', () => {
  it('passes a detected GTIN to the form', async () => {
    const onDetected = vi.fn();
    const {container} = render(<SeedBarcodeScanner onDetected={onDetected} />);
    await waitFor(() => expect(container.querySelector('barcode-scanner')).toBeInTheDocument());
    fireEvent(container.querySelector('barcode-scanner'), new CustomEvent('barcode-scanner-state', {detail: {state: 'detected', barcode: '9310428001017'}}));
    expect(onDetected).toHaveBeenCalledWith('9310428001017');
  });

  it('rejects a scanned barcode that is not a GTIN-12 or GTIN-13', async () => {
    const onDetected = vi.fn();
    const {container} = render(<SeedBarcodeScanner onDetected={onDetected} />);
    await waitFor(() => expect(container.querySelector('barcode-scanner')).toBeInTheDocument());
    fireEvent(container.querySelector('barcode-scanner'), new CustomEvent('barcode-scanner-state', {detail: {state: 'detected', barcode: '12345678'}}));
    expect(onDetected).not.toHaveBeenCalled();
  });

  it('uses a shorter scanner on mobile in the inline form', async () => {
    vi.stubGlobal('matchMedia', () => ({matches: true, addEventListener: vi.fn(), removeEventListener: vi.fn()}));
    const {container} = render(<SeedBarcodeScanner onDetected={vi.fn()} compactOnMobile />);
    await waitFor(() => expect(container.querySelector('barcode-scanner')?.wrapperStyle?.height).toBe('150px'));
    vi.unstubAllGlobals();
  });

  it('sets the scanner locale before showing it', async () => {
    render(<SeedBarcodeScanner onDetected={vi.fn()} locale="fr" />);
    await waitFor(() => expect(setLocale).toHaveBeenCalledWith('fr'));
  });

});
