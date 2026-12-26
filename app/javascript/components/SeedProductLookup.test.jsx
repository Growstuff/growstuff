import {render, screen, waitFor} from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import {afterEach, describe, expect, it, vi} from 'vitest';

import SeedProductLookup from './SeedProductLookup';

vi.mock('../api', () => ({getJson: vi.fn(), patchJson: vi.fn(), postJson: vi.fn()}));
import {getJson, patchJson, postJson} from '../api';

const labels = {loading: 'Looking up product…', notFound: 'No product found', error: 'Lookup unavailable', capture: 'Add product', productImage: 'Product photo', rearImage: 'Rear product photo', variety: 'Variety', availableIn: 'Available in', productLabels: 'Labels', correctGmo: 'Mark seeds GMO-free', correctingGmo: 'Updating GMO status…', correctVariety: 'Use this variety', correctingVariety: 'Updating variety…', correctBrand: 'Use this brand', correctingBrand: 'Updating brand…', correctionError: 'Could not update', addFrontPhoto: 'Import front photo', addBackPhoto: 'Import back photo', otherPhotos: 'Other photos', choosePhotoOption: 'Add', noPhotos: 'No other photos', changePhoto: 'Change photo', addingFrontPhoto: 'Adding photo…', photoError: 'Could not add photo', cancelPhoto: 'Close photos', frontPhoto: 'Front', backPhoto: 'Back', photoNumber: 'Photo', confirmPhoto: 'Ready to add this photo?', confirmAddPhoto: 'Add photo', photoAttribution: 'Photo from Open Products Facts', photoLicense: 'CC BY-SA 3.0'};
const renderLookup = (props = {}) => render(<SeedProductLookup barcode="9310428001017" labels={labels} {...props} />);

afterEach(() => { vi.unstubAllGlobals(); getJson.mockReset(); patchJson.mockReset(); postJson.mockReset(); });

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

  it('shows the product variety from Folksonomy', async () => {
    const fetch = vi.fn()
      .mockResolvedValueOnce({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds'}})})
      .mockResolvedValueOnce({ok: true, json: async () => [{k: 'variety', v: 'Roma', owner: ''}]});
    vi.stubGlobal('fetch', fetch);
    renderLookup();
    expect(await screen.findByText('Variety: Roma')).toBeInTheDocument();
  });

  it('requests variety from the Folksonomy API', async () => {
    const fetch = vi.fn()
      .mockResolvedValueOnce({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds'}})})
      .mockResolvedValueOnce({ok: true, json: async () => []});
    vi.stubGlobal('fetch', fetch);
    renderLookup();
    await screen.findByText('Tomato seeds');
    expect(fetch).toHaveBeenCalledWith('https://api.folksonomy.openfoodfacts.org/product/9310428001017/variety', expect.objectContaining({signal: expect.any(AbortSignal)}));
  });

  it('still shows the product if Folksonomy is unavailable', async () => {
    const fetch = vi.fn()
      .mockResolvedValueOnce({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds'}})})
      .mockRejectedValueOnce(new Error('network error'));
    vi.stubGlobal('fetch', fetch);
    renderLookup();
    expect(await screen.findByText('Tomato seeds')).toBeInTheDocument();
  });

  it('shows countries where the product is available', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds', countries: 'Australia, New Zealand'}})})));
    renderLookup();
    expect(await screen.findByText('Available in: Australia, New Zealand')).toBeInTheDocument();
  });

  it('shows labels from the product API', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds', labels: 'No GMOs'}})})));
    renderLookup();
    expect(await screen.findByText('Labels: No GMOs')).toBeInTheDocument();
  });

  it('offers an editor a different product brand', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {brands: 'Yates'}})})));
    renderLookup({canUpdateBrand: true, seedBrand: 'Old brand'});
    expect(await screen.findByRole('button', {name: labels.correctBrand})).toBeInTheDocument();
  });

  it('saves only the selected brand', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {brands: ' Yates '}})})));
    patchJson.mockImplementation(() => new Promise(() => {}));
    renderLookup({canUpdateBrand: true, seedUrl: '/seeds/tomato'});
    await userEvent.click(await screen.findByRole('button', {name: labels.correctBrand}));
    expect(patchJson).toHaveBeenCalledWith('/seeds/tomato.json', {seed: {brand: 'Yates'}});
  });

  it('does not offer an existing matching brand', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {brands: 'Yates', product_name: 'Seeds'}})})));
    renderLookup({canUpdateBrand: true, seedBrand: 'Yates'});
    await screen.findByText('Seeds — Yates');
    expect(screen.queryByRole('button', {name: labels.correctBrand})).not.toBeInTheDocument();
  });

  it('does not offer a brand exceeding the seed field limit', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {brands: 'a'.repeat(101), product_name: 'Seeds'}})})));
    renderLookup({canUpdateBrand: true});
    await screen.findByText(/^Seeds —/);
    expect(screen.queryByRole('button', {name: labels.correctBrand})).not.toBeInTheDocument();
  });

  it('offers a GMO correction to the owner for a recognized GMO-free label', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {labels_tags: ['en:no-gmos']}})})));
    renderLookup({seedUrl: '/seeds/tomato', canUpdateGmo: true});
    expect(await screen.findByRole('button', {name: labels.correctGmo})).toBeInTheDocument();
  });

  it('places GMO and variety corrections together below the product details', async () => {
    const fetch = vi.fn()
      .mockResolvedValueOnce({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds', labels: 'No GMOs', labels_tags: ['en:no-gmos']}})})
      .mockResolvedValueOnce({ok: true, json: async () => [{k: 'variety', v: 'Roma'}]});
    vi.stubGlobal('fetch', fetch);
    const {container} = renderLookup({canUpdateGmo: true, canUpdateVariety: true});
    const varietyButton = await screen.findByRole('button', {name: labels.correctVariety});
    const actions = container.querySelector('.seed-product-lookup-actions');
    expect(actions).toContainElement(varietyButton);
  });

  it('updates only the GMO field when correcting it', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {labels_tags: ['en:no-gmos']}})})));
    patchJson.mockImplementation(() => new Promise(() => {}));
    renderLookup({seedUrl: '/seeds/tomato', canUpdateGmo: true});
    await userEvent.click(await screen.findByRole('button', {name: labels.correctGmo}));
    expect(patchJson).toHaveBeenCalledWith('/seeds/tomato.json', {seed: {gmo: 'non-certified GMO-free'}});
  });

  it('reports a failed GMO correction without changing the seed', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {labels_tags: ['en:no-gmos']}})})));
    patchJson.mockResolvedValue({ok: false});
    renderLookup({seedUrl: '/seeds/tomato', canUpdateGmo: true});
    await userEvent.click(await screen.findByRole('button', {name: labels.correctGmo}));
    expect(await screen.findByRole('alert')).toHaveTextContent(labels.correctionError);
  });

  it('does not offer a GMO correction to other viewers', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {labels_tags: ['en:no-gmos']}})})));
    renderLookup();
    await screen.findByText(labels.notFound);
    expect(screen.queryByRole('button', {name: labels.correctGmo})).not.toBeInTheDocument();
  });

  it('does not infer GMO status from unrelated labels', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds', labels: 'Organic', labels_tags: ['en:organic']}})})));
    renderLookup({seedUrl: '/seeds/tomato', canUpdateGmo: true});
    await screen.findByText('Tomato seeds');
    expect(screen.queryByRole('button', {name: labels.correctGmo})).not.toBeInTheDocument();
  });

  it('offers a variety correction for a blank seed variety', async () => {
    const fetch = vi.fn()
      .mockResolvedValueOnce({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds'}})})
      .mockResolvedValueOnce({ok: true, json: async () => [{k: 'variety', v: 'Roma', owner: ''}]});
    vi.stubGlobal('fetch', fetch);
    renderLookup({seedUrl: '/seeds/tomato', canUpdateVariety: true});
    expect(await screen.findByRole('button', {name: labels.correctVariety})).toBeInTheDocument();
  });

  it('updates only the variety field when correcting it', async () => {
    const fetch = vi.fn()
      .mockResolvedValueOnce({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds'}})})
      .mockResolvedValueOnce({ok: true, json: async () => [{k: 'variety', v: 'Roma', owner: ''}]});
    vi.stubGlobal('fetch', fetch);
    patchJson.mockImplementation(() => new Promise(() => {}));
    renderLookup({seedUrl: '/seeds/tomato', canUpdateVariety: true});
    await userEvent.click(await screen.findByRole('button', {name: labels.correctVariety}));
    expect(patchJson).toHaveBeenCalledWith('/seeds/tomato.json', {seed: {variety: 'Roma'}});
  });

  it('does not offer a variety correction to other viewers', async () => {
    const fetch = vi.fn()
      .mockResolvedValueOnce({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds'}})})
      .mockResolvedValueOnce({ok: true, json: async () => [{k: 'variety', v: 'Roma', owner: ''}]});
    vi.stubGlobal('fetch', fetch);
    renderLookup();
    await screen.findByText('Variety: Roma');
    expect(screen.queryByRole('button', {name: labels.correctVariety})).not.toBeInTheDocument();
  });

  it('does not offer a variety that exceeds the seed field limit', async () => {
    const fetch = vi.fn()
      .mockResolvedValueOnce({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds'}})})
      .mockResolvedValueOnce({ok: true, json: async () => [{k: 'variety', v: 'a'.repeat(101), owner: ''}]});
    vi.stubGlobal('fetch', fetch);
    renderLookup({seedUrl: '/seeds/tomato', canUpdateVariety: true});
    await screen.findByText(/^Variety:/);
    expect(screen.queryByRole('button', {name: labels.correctVariety})).not.toBeInTheDocument();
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

  it('offers to add the front photo when permitted', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {image_front_url: 'https://images.openproductsfacts.org/front.jpg', image_front_small_url: 'https://images.openproductsfacts.org/thumb.jpg'}})})));
    renderLookup({canAddFrontPhoto: true, importPhotoUrl: '/seeds/tomato/import_product_photo'});
    expect(await screen.findByRole('button', {name: labels.addFrontPhoto})).toBeInTheDocument();
  });

  it('places the front-photo import in the common actions area', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {image_front_url: 'https://images.openproductsfacts.org/front.jpg'}})})));
    const {container} = renderLookup({canAddFrontPhoto: true});
    const button = await screen.findByRole('button', {name: labels.addFrontPhoto});
    expect(container.querySelector('.seed-product-lookup-actions')).toContainElement(button);
  });

  it('imports the front photo without browser-provided attribution', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {image_front_url: 'https://images.openproductsfacts.org/front.jpg', image_front_small_url: 'https://images.openproductsfacts.org/thumb.jpg'}})})));
    postJson.mockImplementation(() => new Promise(() => {}));
    renderLookup({canAddFrontPhoto: true, importPhotoUrl: '/seeds/tomato/import_product_photo'});
    await userEvent.click(await screen.findByRole('button', {name: labels.addFrontPhoto}));
    await userEvent.click(screen.getByRole('button', {name: labels.confirmAddPhoto}));
    expect(postJson).toHaveBeenCalledWith('/seeds/tomato/import_product_photo', {side: 'front'});
  });

  it('links the photo licence explanation to CC BY-SA 3.0', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {image_front_url: 'https://images.openproductsfacts.org/front.jpg', image_front_small_url: 'https://images.openproductsfacts.org/thumb.jpg'}})})));
    renderLookup({canAddFrontPhoto: true});
    await userEvent.click(await screen.findByRole('button', {name: labels.addFrontPhoto}));
    expect(screen.getByRole('link', {name: labels.photoLicense})).toHaveAttribute('href', 'https://creativecommons.org/licenses/by-sa/3.0/deed.en');
  });

  it('does not offer importing photos to visitors', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Tomato seeds', image_front_url: 'https://images.openproductsfacts.org/front.jpg', image_front_small_url: 'https://images.openproductsfacts.org/thumb.jpg'}})})));
    renderLookup();
    await screen.findByText('Tomato seeds');
    expect(screen.queryByRole('button', {name: labels.addFrontPhoto})).not.toBeInTheDocument();
  });

  it('offers a back-photo import in the common actions area', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {image_back_url: 'https://images.openproductsfacts.org/back.jpg'}})})));
    const {container} = renderLookup({canAddBackPhoto: true});
    const button = await screen.findByRole('button', {name: labels.addBackPhoto});
    expect(container.querySelector('.seed-product-lookup-actions')).toContainElement(button);
  });

  it('imports the back photo without browser-provided attribution', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {image_back_url: 'https://images.openproductsfacts.org/back.jpg'}})})));
    postJson.mockImplementation(() => new Promise(() => {}));
    renderLookup({canAddBackPhoto: true, importPhotoUrl: '/seeds/tomato/import_product_photo'});
    await userEvent.click(await screen.findByRole('button', {name: labels.addBackPhoto}));
    await userEvent.click(screen.getByRole('button', {name: labels.confirmAddPhoto}));
    expect(postJson).toHaveBeenCalledWith('/seeds/tomato/import_product_photo', {side: 'back'});
  });

  it('shows all available product photos in a modal', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Seeds'}})})));
    getJson.mockResolvedValue({ok: true, data: {photos: [{id: '3', thumbnail_url: 'https://images.openproductsfacts.org/3.100.jpg'}]}});
    renderLookup({canImportPhoto: true, productPhotosUrl: '/seeds/tomato/product_photos'});
    await userEvent.click(await screen.findByRole('button', {name: labels.otherPhotos}));
    expect(await screen.findByRole('button', {name: 'Add Photo 3'})).toBeInTheDocument();
  });

  it('imports a chosen additional photo by ID', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => ({ok: true, json: async () => ({status: 1, product: {product_name: 'Seeds'}})})));
    getJson.mockResolvedValue({ok: true, data: {photos: [{id: '3', thumbnail_url: 'https://images.openproductsfacts.org/3.100.jpg'}]}});
    postJson.mockImplementation(() => new Promise(() => {}));
    renderLookup({canImportPhoto: true, productPhotosUrl: '/seeds/tomato/product_photos', importPhotoUrl: '/seeds/tomato/import_product_photo'});
    await userEvent.click(await screen.findByRole('button', {name: labels.otherPhotos}));
    await userEvent.click(await screen.findByRole('button', {name: 'Add Photo 3'}));
    await userEvent.click(screen.getByRole('button', {name: labels.confirmAddPhoto}));
    expect(postJson).toHaveBeenCalledWith('/seeds/tomato/import_product_photo', {image_id: '3'});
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
    await waitFor(() => expect(fetch).toHaveBeenCalledWith('https://world.openproductsfacts.org/api/v2/product/9310428001017.json?fields=product_name,brands,countries,labels,labels_tags,image_front_url,image_front_small_url,image_back_url,image_back_small_url', expect.objectContaining({signal: expect.any(AbortSignal)})));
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
