import {fireEvent, render, screen} from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import {afterEach, describe, expect, it, vi} from 'vitest';

import SaveSeedsModal from './SaveSeedsModal';

vi.mock('@openfoodfacts/openfoodfacts-webcomponents', () => ({setLocale: vi.fn(async () => {})}));

const planting = {id: 1, url: '/plantings/tomato', crop: {name: 'Tomato'}};
const form = {parent_planting_id: 77, saved_at: '2025-06-10', tradable_to_values: ['nowhere', 'locally'], location: 'Wellington', settings_url: '/settings'};

function stubFetch(...replies) {
  const fetch = vi.fn();
  replies.forEach((reply) => fetch.mockResolvedValueOnce({ok: reply.ok ?? true, status: reply.status ?? 200, json: async () => reply.data ?? {}}));
  vi.stubGlobal('fetch', fetch);
  return fetch;
}

function setup() {
  const onSaved = vi.fn();
  render(<SaveSeedsModal planting={planting} onClose={vi.fn()} onSaved={onSaved} />);
  return onSaved;
}

const next = () => userEvent.click(screen.getByRole('button', {name: 'Next'}));

function supportScanning() {
  vi.stubGlobal('BarcodeDetector', class {});
  vi.stubGlobal('navigator', Object.assign(Object.create(navigator), {
    mediaDevices: {getUserMedia: vi.fn()}, permissions: {query: vi.fn()},
  }));
}

afterEach(() => vi.unstubAllGlobals());

describe('SaveSeedsModal', () => {
  it('is titled for the crop', () => {
    stubFetch({data: form});
    setup();
    expect(screen.getByRole('dialog', {name: 'Save Tomato seeds'})).toBeInTheDocument();
  });

  it('loads the seed form for the planting', async () => {
    const fetch = stubFetch({data: form});
    setup();
    await screen.findByLabelText('About how many seeds?');
    expect(fetch).toHaveBeenCalledWith('/plantings/tomato/seeds/new.json', expect.anything());
  });

  it('fills the amount from a quick choice', async () => {
    stubFetch({data: form});
    setup();
    await userEvent.click(await screen.findByRole('button', {name: 'About 100'}));
    expect(screen.getByLabelText('About how many seeds?')).toHaveValue(100);
  });

  it('prefills the amount from a matched packet', async () => {
    stubFetch({data: form});
    render(<SaveSeedsModal planting={planting} scannedSeed={{quantity: 50}} onClose={vi.fn()} onSaved={vi.fn()} />);
    expect(await screen.findByLabelText('About how many seeds?')).toHaveValue(50);
  });

  it('does not repeat the scanner on the quantity step after a barcode step', async () => {
    supportScanning();
    stubFetch({data: form});
    render(<SaveSeedsModal crop={{id: 2, name: 'Tomato'}} source="bought" showBarcodeScanner={false} onClose={vi.fn()} onSaved={vi.fn()} />);
    await screen.findByLabelText('About how many seeds?');
    expect(screen.queryByText('Loading scanner…')).not.toBeInTheDocument();
  });

  it('offers an optional variety on the final step', async () => {
    stubFetch({data: form});
    setup();
    await screen.findByLabelText('About how many seeds?');
    await next();
    await next();
    expect(screen.getByLabelText('Variety (optional)')).toBeInTheDocument();
  });

  it('prefills the final-step variety from the planting', async () => {
    stubFetch({data: {...form, variety: 'Little Gem'}});
    setup();
    await screen.findByLabelText('About how many seeds?');
    await next();
    await next();
    expect(screen.getByLabelText('Variety (optional)')).toHaveValue('Little Gem');
  });

  it('summarises an unknown amount', async () => {
    stubFetch({data: form});
    setup();
    await screen.findByLabelText('About how many seeds?');
    await next();
    expect(screen.getByText('Not sure')).toBeInTheDocument();
  });

  it('keeps them out of trade to start with', async () => {
    stubFetch({data: form});
    setup();
    await screen.findByLabelText('About how many seeds?');
    await next();
    expect(screen.getByLabelText('Not for trade')).toBeChecked();
  });

  it('says where they are offered from', async () => {
    stubFetch({data: form});
    setup();
    await screen.findByLabelText('About how many seeds?');
    await next();
    await userEvent.click(screen.getByLabelText('Locally'));
    expect(screen.getByText('Offered from Wellington.')).toBeInTheDocument();
  });

  it('asks for a location when there is none', async () => {
    stubFetch({data: {...form, location: null}});
    setup();
    await screen.findByLabelText('About how many seeds?');
    await next();
    await userEvent.click(screen.getByLabelText('Locally'));
    expect(screen.getByRole('link', {name: 'Set your location'})).toHaveAttribute('href', '/settings');
  });

  it('posts the seeds', async () => {
    const fetch = stubFetch({data: form}, {status: 201, data: {seed: {url: '/seeds/1'}}});
    setup();
    await userEvent.type(await screen.findByLabelText('About how many seeds?'), '50');
    await next();
    await next();
    await userEvent.click(screen.getByRole('button', {name: 'Save seeds'}));
    expect(JSON.parse(fetch.mock.calls[1][1].body).seed).toMatchObject({parent_planting_id: 77, saved_at: '2025-06-10', quantity: '50', tradable_to: 'nowhere'});
  });

  it('requests a flash when the caller reloads after saving', async () => {
    const fetch = stubFetch({data: form}, {status: 201, data: {seed: {url: '/seeds/1'}}});
    render(<SaveSeedsModal planting={planting} flashOnReload onClose={vi.fn()} onSaved={vi.fn()} />);
    await screen.findByLabelText('About how many seeds?');
    await next();
    await next();
    await userEvent.click(screen.getByRole('button', {name: 'Save seeds'}));
    expect(fetch.mock.calls[1][0]).toBe('/seeds.json?show_seed_flash=1');
  });

  it('saves optional brand and barcode for bought seeds', async () => {
    const fetch = stubFetch({data: form}, {status: 201, data: {seed: {url: '/seeds/1'}}});
    render(<SaveSeedsModal crop={{id: 2, name: 'Tomato'}} source="bought" onClose={vi.fn()} onSaved={vi.fn()} />);
    await screen.findByLabelText('About how many seeds?');
    await next();
    await next();
    await userEvent.type(screen.getByLabelText('Variety (optional)'), 'Roma');
    await userEvent.type(screen.getByLabelText('Brand (optional)'), 'Yates');
    await userEvent.type(screen.getByLabelText('Barcode (optional)'), '9310428001017');
    await userEvent.click(screen.getByRole('button', {name: 'Save seeds'}));
    expect(JSON.parse(fetch.mock.calls[1][1].body).seed).toMatchObject({source: 'retail outlet', variety: 'Roma', brand: 'Yates', barcode: '9310428001017'});
  });

  it('accepts only 12- or 13-digit barcodes when entered', async () => {
    stubFetch({data: form});
    render(<SaveSeedsModal crop={{id: 2, name: 'Tomato'}} source="bought" onClose={vi.fn()} onSaved={vi.fn()} />);
    await screen.findByLabelText('About how many seeds?');
    await next();
    await next();
    const barcode = screen.getByLabelText('Barcode (optional)');
    expect(barcode).toHaveAttribute('pattern', '[0-9]{12,13}');
  });

  it('shows the scanner for bought seeds in supported browsers', async () => {
    supportScanning();
    stubFetch({data: form});
    render(<SaveSeedsModal crop={{id: 2, name: 'Tomato'}} source="bought" onClose={vi.fn()} onSaved={vi.fn()} />);
    await screen.findByLabelText('About how many seeds?');
    expect(await screen.findByText('Tap to scan the barcode on your seed packet')).toBeInTheDocument();
  });

  it('hides the scanner when the browser lacks barcode detection', async () => {
    stubFetch({data: form});
    render(<SaveSeedsModal crop={{id: 2, name: 'Tomato'}} source="bought" onClose={vi.fn()} onSaved={vi.fn()} />);
    await screen.findByLabelText('About how many seeds?');
    expect(screen.queryByText('Tap to scan the barcode on your seed packet')).not.toBeInTheDocument();
  });

  it('fills the barcode input when a barcode is scanned', async () => {
    supportScanning();
    stubFetch({data: form}, {data: {seed: {variety: 'Roma', brand: 'Yates', organic: 'certified organic', plant_before: '2030-12-31'}}});
    render(<SaveSeedsModal crop={{id: 2, name: 'Tomato'}} source="bought" onClose={vi.fn()} onSaved={vi.fn()} />);
    await screen.findByLabelText('About how many seeds?');
    const scanner = await screen.findByText('Tap to scan the barcode on your seed packet');
    fireEvent(scanner.closest('barcode-scanner'), new CustomEvent('barcode-scanner-state', {detail: {state: 'detected', barcode: '9310428001017'}}));
    await next();
    await next();
    expect(screen.getByLabelText('Barcode (optional)')).toHaveValue('9310428001017');
    expect(await screen.findByLabelText('Variety (optional)')).toHaveValue('Roma');
  });

  it('saves matched packet details but not plant before', async () => {
    supportScanning();
    const fetch = stubFetch({data: form}, {data: {seed: {organic: 'certified organic', sow_months: [3, 4], plant_before: '2030-12-31'}}},
      {status: 201, data: {seed: {url: '/seeds/1'}}});
    render(<SaveSeedsModal crop={{id: 2, name: 'Tomato'}} source="bought" onClose={vi.fn()} onSaved={vi.fn()} />);
    const scanner = await screen.findByText('Tap to scan the barcode on your seed packet');
    fireEvent(scanner.closest('barcode-scanner'), new CustomEvent('barcode-scanner-state', {detail: {state: 'detected', barcode: '9310428001017'}}));
    await screen.findByLabelText('About how many seeds?');
    await next();
    await next();
    await userEvent.click(screen.getByRole('button', {name: 'Save seeds'}));
    const seed = JSON.parse(fetch.mock.calls[2][1].body).seed;
    expect(seed).toMatchObject({organic: 'certified organic', sow_months: [3, 4], barcode: '9310428001017'});
    expect(seed).not.toHaveProperty('plant_before');
  });

  it('drops hidden facts from the previous packet when scanning another barcode', async () => {
    supportScanning();
    const fetch = stubFetch({data: form}, {data: {seed: {quantity: 50, sow_months: [3, 4], how_to_sow: 'Direct sow'}}},
      {data: {seed: {brand: 'New brand'}}}, {status: 201, data: {seed: {url: '/seeds/1'}}});
    render(<SaveSeedsModal crop={{id: 2, name: 'Tomato'}} source="bought" onClose={vi.fn()} onSaved={vi.fn()} />);
    const scanner = (await screen.findByText('Tap to scan the barcode on your seed packet')).closest('barcode-scanner');
    fireEvent(scanner, new CustomEvent('barcode-scanner-state', {detail: {state: 'detected', barcode: '123456789012'}}));
    await vi.waitFor(() => expect(screen.getByLabelText('About how many seeds?')).toHaveValue(50));
    fireEvent(scanner, new CustomEvent('barcode-scanner-state', {detail: {state: 'detected', barcode: '9310428001017'}}));
    await vi.waitFor(() => expect(fetch).toHaveBeenCalledTimes(3));
    await next();
    await next();
    await userEvent.click(screen.getByRole('button', {name: 'Save seeds'}));
    expect(JSON.parse(fetch.mock.calls[3][1].body).seed).not.toHaveProperty('sow_months');
  });

  it('keeps a manually entered amount when scanning another barcode', async () => {
    supportScanning();
    stubFetch({data: form}, {data: {seed: {quantity: 50}}}, {data: {seed: {quantity: 100}}});
    render(<SaveSeedsModal crop={{id: 2, name: 'Tomato'}} source="bought" onClose={vi.fn()} onSaved={vi.fn()} />);
    const scanner = (await screen.findByText('Tap to scan the barcode on your seed packet')).closest('barcode-scanner');
    fireEvent(scanner, new CustomEvent('barcode-scanner-state', {detail: {state: 'detected', barcode: '123456789012'}}));
    const quantity = await screen.findByLabelText('About how many seeds?');
    await vi.waitFor(() => expect(quantity).toHaveValue(50));
    await userEvent.clear(quantity);
    await userEvent.type(quantity, '75');
    fireEvent(scanner, new CustomEvent('barcode-scanner-state', {detail: {state: 'detected', barcode: '9310428001017'}}));
    await vi.waitFor(() => expect(screen.getByLabelText('About how many seeds?')).toHaveValue(75));
  });

  it('does not offer retail fields for seeds saved from a planting', async () => {
    stubFetch({data: form});
    setup();
    await screen.findByLabelText('About how many seeds?');
    await next();
    await next();
    expect(screen.queryByLabelText('Brand (optional)')).not.toBeInTheDocument();
  });

  it('hands the new seed to onSaved', async () => {
    stubFetch({data: form}, {status: 201, data: {seed: {url: '/seeds/1'}}});
    const onSaved = setup();
    await screen.findByLabelText('About how many seeds?');
    await next();
    await next();
    await userEvent.click(screen.getByRole('button', {name: 'Save seeds'}));
    expect(onSaved).toHaveBeenCalledWith({url: '/seeds/1'});
  });

  it('lists the server\'s reasons', async () => {
    stubFetch({data: form}, {ok: false, status: 422, data: {errors: {quantity: ['is negative']}}});
    setup();
    await screen.findByLabelText('About how many seeds?');
    await next();
    await next();
    await userEvent.click(screen.getByRole('button', {name: 'Save seeds'}));
    expect(await screen.findByText('Quantity is negative')).toBeInTheDocument();
  });

  it('says when the form could not be loaded', async () => {
    stubFetch({ok: false, status: 500});
    setup();
    expect(await screen.findByRole('alert')).toHaveTextContent('Couldn’t load the seed form');
  });
});
