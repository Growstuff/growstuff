import React, {useEffect, useState} from 'react';

export default function SeedProductLookup({barcode, labels}) {
  const [result, setResult] = useState(null);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    const controller = new AbortController();
    setLoading(true);
    setResult(null);
    (async () => {
      try {
        const response = await fetch(`https://world.openproductsfacts.org/api/v2/product/${encodeURIComponent(barcode)}.json?fields=product_name,brands,variety,countries,image_front_small_url,image_back_small_url`, {signal: controller.signal});
        if (response.status === 404) {
          setResult({message: labels.notFound});
        } else if (!response.ok) {
          throw new Error('Lookup failed');
        } else {
          const data = await response.json();
          setResult(data.status === 1 && data.product ? {product: data.product} : {message: labels.notFound});
        }
      } catch (error) {
        if (error.name !== 'AbortError') setResult({message: labels.error});
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    })();
    return () => controller.abort();
  }, [barcode, labels.notFound, labels.error]);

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
        </div>
      )}
      {result?.message && <span role="status">{result.message}</span>}
      {result?.message === labels.notFound && (
        <p className="mb-0 mt-2">
          <a className="btn btn-outline-secondary btn-sm" href={`https://world.openproductsfacts.org/cgi/product.pl?type=search_or_add&action=display&code=${encodeURIComponent(barcode)}`} target="_blank" rel="noopener noreferrer">{labels.capture}</a>
        </p>
      )}
    </div>
  );
}
