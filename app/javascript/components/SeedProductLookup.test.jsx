import {render, screen, waitFor} from '@testing-library/react';
import {afterEach, describe, expect, it, vi} from 'vitest';

import SeedProductLookup from './SeedProductLookup';

const labels = {loading: 'Looking up product…', notFound: 'No product found', error: 'Lookup unavailable', capture: 'Add product', productImage: 'Product photo', rearImage: 'Rear product photo', variety: 'Variety', availableIn: 'Available in'};
const renderLookup = () => render(<SeedProductLookup barcode="9310428001017" labels={labels} />);

afterEach(() => vi.unstubAllGlobals());

describe('SeedProductLookup', () => {
  it('requests product data when displayed', async () => {
    const fetch = vi.fn();
    vi.stubGlobal('fetch', fetch);
    renderLookup();
    await waitFor(() => expect(fetch).toHaveBeenCalledOnce());
  });

  it('shows product details returned by the barcode API', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds', brands: 'Yates'}})})));
    renderLookup();
    expect(await screen.findByText('Tomato seeds — Yates')).toBeInTheDocument();
  });

  it('marks a found product so its licensing details can be shown', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds'}})})));
    const {container} = renderLookup();
    await screen.findByText('Tomato seeds');
    expect(container.querySelector('[data-product-found]')).toBeInTheDocument();
  });

  it('shows a product thumbnail when available', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds', image_front_small_url: 'https://images.openproductsfacts.org/example.jpg'}})})));
    renderLookup();
    expect(await screen.findByRole('img', {name: 'Tomato seeds'})).toHaveAttribute('src', 'https://images.openproductsfacts.org/example.jpg');
  });

  it('shows the product variety when supplied', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds', variety: 'Roma'}})})));
    renderLookup();
    expect(await screen.findByText('Variety: Roma')).toBeInTheDocument();
  });

  it('shows countries where the product is available', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds', countries: 'Australia, New Zealand'}})})));
    renderLookup();
    expect(await screen.findByText('Available in: Australia, New Zealand')).toBeInTheDocument();
  });

  it('shows a rear thumbnail when available', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds', image_back_small_url: 'https://images.openproductsfacts.org/back.jpg'}})})));
    renderLookup();
    expect(await screen.findByRole('img', {name: labels.rearImage})).toHaveAttribute('src', 'https://images.openproductsfacts.org/back.jpg');
  });

  it('links the rear thumbnail to the product in a new tab', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {image_back_small_url: 'https://images.openproductsfacts.org/back.jpg'}})})));
    renderLookup();
    const thumbnail = await screen.findByRole('img', {name: labels.rearImage});
    expect(thumbnail.closest('a')).toHaveAttribute('href', 'https://world.openproductsfacts.org/product/9310428001017');
  });

  it('links the thumbnail to the product in a new tab', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds', image_front_small_url: 'https://images.openproductsfacts.org/example.jpg'}})})));
    renderLookup();
    const thumbnail = await screen.findByRole('img', {name: 'Tomato seeds'});
    expect(thumbnail.closest('a')).toHaveAttribute('href', 'https://world.openproductsfacts.org/product/9310428001017');
  });

  it('opens the thumbnail link safely in a new tab', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {image_front_small_url: 'https://images.openproductsfacts.org/example.jpg'}})})));
    renderLookup();
    const thumbnail = await screen.findByRole('img', {name: labels.productImage});
    expect(thumbnail.closest('a')).toHaveAttribute('target', '_blank');
  });

  it('isolates the thumbnail link from the new tab', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {image_front_small_url: 'https://images.openproductsfacts.org/example.jpg'}})})));
    renderLookup();
    const thumbnail = await screen.findByRole('img', {name: labels.productImage});
    expect(thumbnail.closest('a')).toHaveAttribute('rel', 'noopener noreferrer');
  });

  it('omits the thumbnail when none is available', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds'}})})));
    renderLookup();
    await screen.findByText('Tomato seeds');
    expect(screen.queryByRole('img')).not.toBeInTheDocument();
  });

  it('looks up the barcode on Open Products Facts', async () => {
    const fetch = vi.fn(async () => ({status: 404}));
    vi.stubGlobal('fetch', fetch);
    renderLookup();
    await waitFor(() => expect(fetch).toHaveBeenCalledWith('https://world.openproductsfacts.org/api/v2/product/9310428001017.json?fields=product_name,brands,variety,countries,image_front_small_url,image_back_small_url', expect.objectContaining({signal: expect.any(AbortSignal)})));
  });

  it('reports when the barcode is not in the database', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({status: 404})));
    renderLookup();
    expect(await screen.findByText(labels.notFound)).toBeInTheDocument();
  });

  it('suggests adding a missing product with its barcode', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({status: 404})));
    renderLookup();
    expect(await screen.findByRole('link', {name: labels.capture})).toHaveAttribute('href', 'https://world.openproductsfacts.org/cgi/product.pl?type=search_or_add&action=display&code=9310428001017');
  });

  it('styles the add-product link as a button', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({status: 404})));
    renderLookup();
    expect(await screen.findByRole('link', {name: labels.capture})).toHaveClass('btn');
  });

  it('reports a failed lookup without changing the seed', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => { throw new Error('network error'); }));
    renderLookup();
    expect(await screen.findByText(labels.error)).toBeInTheDocument();
  });
});
