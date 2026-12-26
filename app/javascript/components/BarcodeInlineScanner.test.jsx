import {render, screen} from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import {describe, expect, it, vi} from 'vitest';

const {canScanBarcode} = vi.hoisted(() => ({canScanBarcode: vi.fn()}));
vi.mock('./SeedBarcodeScanner', () => ({
  canScanBarcode,
  default: ({onDetected}) => <button type="button" onClick={() => onDetected('9310428001017')}>Scan packet</button>,
}));

import BarcodeInlineScanner from './BarcodeInlineScanner';

describe('BarcodeInlineScanner', () => {
  it('fills the inline barcode field after a scan', async () => {
    canScanBarcode.mockReturnValue(true);
    render(<form><input name="seed[barcode]" defaultValue="" /><BarcodeInlineScanner /></form>);
    await userEvent.click(screen.getByRole('button', {name: 'Scan packet'}));
    expect(screen.getByRole('textbox')).toHaveValue('9310428001017');
  });

  it('hides the scanner in an unsupported browser', () => {
    canScanBarcode.mockReturnValue(false);
    render(<form><input name="seed[barcode]" /><BarcodeInlineScanner /></form>);
    expect(screen.queryByRole('button', {name: 'Scan packet'})).not.toBeInTheDocument();
  });
});
