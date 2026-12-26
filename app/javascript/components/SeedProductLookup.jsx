import React, {useEffect, useState} from 'react';

import {getJson, patchJson, postJson} from '../api';
import Modal from './Modal';

export default function SeedProductLookup({barcode, labels, seedUrl, seedBrand, canUpdateBrand = false, canUpdateGmo = false, canUpdateVariety = false, canImportPhoto = false, canAddFrontPhoto = false, canAddBackPhoto = false, importPhotoUrl, productPhotosUrl}) {
  const [result, setResult] = useState(null);
  const [loading, setLoading] = useState(false);
  const [savingField, setSavingField] = useState(null);
  const [saveError, setSaveError] = useState(null);
  const [photoError, setPhotoError] = useState(false);
  const [photoDialogOpen, setPhotoDialogOpen] = useState(false);
  const [chosenPhoto, setChosenPhoto] = useState(null);
  const [photoOptions, setPhotoOptions] = useState(null);
  const [loadingPhotos, setLoadingPhotos] = useState(false);

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setResult(null);
    (async () => {
      try {
        const response = await fetch(`https://world.openproductsfacts.org/api/v2/product/${encodeURIComponent(barcode)}.json?fields=product_name,brands,countries,labels,labels_tags,image_front_url,image_front_small_url,image_back_url,image_back_small_url`, {signal: controller.signal});
        if (response.status === 404) {
          setResult({message: labels.notFound});
        } else if (!response.ok) {
          throw new Error('Lookup failed');
        } else {
          const data = await response.json();
          if (data.status === 1 && data.product) {
            let variety;
            try {
              const tagsResponse = await fetch(`https://api.folksonomy.openfoodfacts.org/product/${encodeURIComponent(barcode)}/variety`, {signal: controller.signal});
              if (tagsResponse.ok) {
                const tags = await tagsResponse.json();
                variety = (Array.isArray(tags) ? tags.find((tag) => tag.k === 'variety' && !tag.owner) : tags)?.v;
              }
            } catch (error) {
              if (error.name === 'AbortError') return;
              // Folksonomy is optional; still show the product if it is unavailable.
            }
            setResult({product: {...data.product, variety}});
          } else {
            setResult({message: labels.notFound});
          }
        }
      } catch (error) {
        if (error.name !== 'AbortError') setResult({message: labels.error});
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    })();
    return () => controller.abort();
  }, [barcode, labels.notFound, labels.error]);

  async function correct(field, value) {
    setSavingField(field);
    setSaveError(null);
    try {
      const response = await patchJson(`${seedUrl}.json`, {seed: {[field]: value}});
      if (response.ok) {
        window.location.reload();
        return;
      }
    } catch (_) {
      // Keep the existing value and offer a retry on a failed request.
    }
    setSaveError(field);
    setSavingField(null);
  }

  function openPhoto(side) {
    setPhotoDialogOpen(true);
    setPhotoOptions(null);
    setChosenPhoto({id: side, thumbnail_url: result.product[`image_${side}_url`], label: side});
    setPhotoError(false);
  }

  async function openPhotoPicker() {
    setPhotoDialogOpen(true);
    setChosenPhoto(null);
    setPhotoOptions(null);
    setPhotoError(false);
    setLoadingPhotos(true);
    try {
      const response = await getJson(productPhotosUrl);
      if (response.ok && Array.isArray(response.data?.photos)) {
        setPhotoOptions(response.data.photos);
        return;
      }
    } catch (_) {
      // Offer a retry if the provider is unavailable.
    } finally {
      setLoadingPhotos(false);
    }
    setPhotoError(true);
  }

  async function addPhoto(photo) {
    setSavingField('photo');
    setPhotoError(false);
    try {
      const response = await postJson(importPhotoUrl, photo.raw ? {image_id: photo.id} : {side: photo.id});
      if (response.ok) {
        setPhotoDialogOpen(false);
        window.location.reload();
        return;
      }
    } catch (_) {
      // Leave the original photo untouched if the import fails.
    }
    setPhotoError(true);
    setSavingField(null);
  }

  const suggestedVariety = typeof result?.product?.variety === 'string' ? result.product.variety.trim() : '';
  const suggestedBrand = typeof result?.product?.brands === 'string' ? result.product.brands.trim() : '';
  const showBrandAction = canUpdateBrand && suggestedBrand && suggestedBrand.length <= 100 && suggestedBrand !== (seedBrand || '').trim();

  return (
    <div className="mt-1">
      {loading && <span role="status">{labels.loading}</span>}
      {result?.product && (
        <div role="status" data-product-found="">
          <div className="d-flex gap-2 mb-2">
            {result.product.image_front_small_url && (
              <a href={`https://world.openproductsfacts.org/product/${encodeURIComponent(barcode)}`} target="_blank" rel="noopener noreferrer">
                <img src={result.product.image_front_small_url} alt={result.product.product_name || labels.productImage} className="img-fluid rounded" loading="lazy" />
              </a>
            )}
            {result.product.image_back_small_url && (
              <a href={`https://world.openproductsfacts.org/product/${encodeURIComponent(barcode)}`} target="_blank" rel="noopener noreferrer">
                <img src={result.product.image_back_small_url} alt={labels.rearImage} className="img-fluid rounded" loading="lazy" />
              </a>
            )}
          </div>
          <p className="mb-0">{[result.product.product_name, result.product.brands].filter(Boolean).join(' — ') || labels.notFound}</p>
          {result.product.variety && <p className="mb-0">{labels.variety}: {result.product.variety}</p>}
          {result.product.countries && <p className="mb-0">{labels.availableIn}: {result.product.countries}</p>}
          {result.product.labels && <p className="mb-0">{labels.productLabels}: {result.product.labels}</p>}
        </div>
      )}
      {result?.message && <span role="status">{result.message}</span>}
      {result?.message === labels.notFound && (
        <p className="mb-0 mt-2">
          <a className="btn btn-outline-secondary btn-sm" href={`https://world.openproductsfacts.org/cgi/product.pl?type=search_or_add&action=display&code=${encodeURIComponent(barcode)}`} target="_blank" rel="noopener noreferrer">{labels.capture}</a>
        </p>
      )}
      {result?.product && (
        showBrandAction ||
        canUpdateVariety && suggestedVariety && suggestedVariety.length <= 100 ||
        canUpdateGmo && result.product.labels_tags?.includes('en:no-gmos') ||
        canAddFrontPhoto && result.product.image_front_url ||
        canAddBackPhoto && result.product.image_back_url || canImportPhoto
      ) && (
        <div className="d-flex flex-wrap gap-2 mt-3 seed-product-lookup-actions">
            {showBrandAction && (
              <div>
                <button type="button" className="btn btn-outline-secondary btn-sm" onClick={() => correct('brand', suggestedBrand)} disabled={!!savingField}>
                  {savingField === 'brand' ? labels.correctingBrand : labels.correctBrand}
                </button>
                {saveError === 'brand' && <p role="alert">{labels.correctionError}</p>}
              </div>
            )}
            {canUpdateVariety && suggestedVariety && suggestedVariety.length <= 100 && (
              <div>
                <button type="button" className="btn btn-outline-secondary btn-sm" onClick={() => correct('variety', suggestedVariety)} disabled={!!savingField}>
                  {savingField === 'variety' ? labels.correctingVariety : labels.correctVariety}
                </button>
                {saveError === 'variety' && <p role="alert">{labels.correctionError}</p>}
              </div>
            )}
            {canUpdateGmo && result.product.labels_tags?.includes('en:no-gmos') && (
              <div>
                <button type="button" className="btn btn-outline-secondary btn-sm" onClick={() => correct('gmo', 'non-certified GMO-free')} disabled={!!savingField}>
                  {savingField === 'gmo' ? labels.correctingGmo : labels.correctGmo}
                </button>
                {saveError === 'gmo' && <p role="alert">{labels.correctionError}</p>}
              </div>
            )}
            {canAddFrontPhoto && result.product.image_front_url && (
              <button type="button" className="btn btn-outline-secondary btn-sm" onClick={() => openPhoto('front')} disabled={!!savingField}>{labels.addFrontPhoto}</button>
            )}
            {canAddBackPhoto && result.product.image_back_url && (
              <button type="button" className="btn btn-outline-secondary btn-sm" onClick={() => openPhoto('back')} disabled={!!savingField}>{labels.addBackPhoto}</button>
            )}
            {canImportPhoto && <button type="button" className="btn btn-outline-secondary btn-sm" onClick={openPhotoPicker} disabled={!!savingField}>{labels.otherPhotos}</button>}
        </div>
      )}
      {photoDialogOpen && (
        <Modal title={chosenPhoto ? (chosenPhoto.label === 'front' ? labels.addFrontPhoto : chosenPhoto.label === 'back' ? labels.addBackPhoto : labels.otherPhotos) : labels.otherPhotos} titleId="product-photo-title" onClose={() => !savingField && setPhotoDialogOpen(false)}>
          <div className="modal-body plant-dialog-body">
            {photoError && <div className="alert alert-danger" role="alert">{labels.photoError}</div>}
            {chosenPhoto ? (
              <div className="crop-confirm photo-picker-confirm">
                <p className="crop-confirm-label">{labels.confirmPhoto}</p>
                <div className="photo-picker-confirm-card">
                  <img src={chosenPhoto.thumbnail_url} alt={chosenPhoto.label === 'front' ? labels.frontPhoto : chosenPhoto.label === 'back' ? labels.backPhoto : `${labels.photoNumber} ${chosenPhoto.id}`} className="photo-picker-preview" />
                  <div className="photo-picker-confirm-details">
                    <p className="photo-picker-confirm-title">{chosenPhoto.label === 'front' ? labels.frontPhoto : chosenPhoto.label === 'back' ? labels.backPhoto : `${labels.photoNumber} ${chosenPhoto.id}`}</p>
                    {photoOptions && <button type="button" className="btn btn-sm btn-outline-secondary" onClick={() => setChosenPhoto(null)} disabled={!!savingField}>{labels.changePhoto}</button>}
                  </div>
                </div>
                <p className="photo-picker-hint mb-0">{labels.photoAttribution} <a href="https://creativecommons.org/licenses/by-sa/3.0/deed.en" target="_blank" rel="noopener noreferrer">{labels.photoLicense}</a></p>
              </div>
            ) : (
              <div className="photo-picker">
                <h3 className="crop-picker-label">{labels.otherPhotos}</h3>
                {loadingPhotos && <p role="status">{labels.loading}</p>}
                {photoError && <button type="button" className="btn btn-outline-secondary btn-sm" onClick={openPhotoPicker}>{labels.otherPhotos}</button>}
                {photoOptions?.length === 0 && <p className="photo-picker-hint">{labels.noPhotos}</p>}
                <div className="photo-picker-grid" aria-busy={loadingPhotos}>
                  {photoOptions?.map((photo) => {
                    const name = photo.label === 'front' ? labels.frontPhoto : photo.label === 'back' ? labels.backPhoto : `${labels.photoNumber} ${photo.id}`;
                    return <button type="button" key={photo.id} className="photo-picker-photo" title={name} aria-label={`${labels.choosePhotoOption} ${name}`} onClick={() => setChosenPhoto({...photo, raw: true})}><img src={photo.thumbnail_url} alt={name} loading="lazy" /></button>;
                  })}
                </div>
              </div>
            )}
          </div>
          <div className="modal-footer justify-content-between">
            <button type="button" className="btn btn-link" onClick={() => setPhotoDialogOpen(false)} disabled={!!savingField}>{labels.cancelPhoto}</button>
            {chosenPhoto && <button type="button" className="btn btn-success btn-plant" onClick={() => addPhoto(chosenPhoto)} disabled={!!savingField}>{savingField === 'photo' ? labels.addingFrontPhoto : labels.confirmAddPhoto}</button>}
          </div>
        </Modal>
      )}
    </div>
  );
}
