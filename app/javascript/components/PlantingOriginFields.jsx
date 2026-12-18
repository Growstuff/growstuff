import React, {useState} from 'react';

// Unlike the origin dialog on View, these fields are a draft until the whole edit
// form is saved. Names also let the full-page Rails form submit them normally.
export default function PlantingOriginFields({initial_value: initialValue, value, onChange, kinds, seeds, seedling_sources: seedlingSources, labels}) {
  const [draft, setDraft] = useState(initialValue);
  const current = value || draft;
  const seedling = current.seedling_attributes || {};

  function change(attributes) {
    const next = {...current, ...attributes};
    if (onChange) onChange(next);
    else setDraft(next);
  }

  const setSeedling = (field) => (event) => change({seedling_attributes: {...seedling, [field]: event.target.value}});

  return (
    <fieldset className="mb-3">
      <legend className="h6">{labels.grown_from}</legend>
      <div className="mb-3">
        <label className="form-label" htmlFor="planting-origin-kind">{labels.method}</label>
        <select
          id="planting-origin-kind" name="planting[planted_from]" className="form-select" value={current.planted_from || ''}
          onChange={(event) => change({planted_from: event.target.value, parent_seed_id: null})}
        >
          <option value="">{labels.not_recorded}</option>
          {kinds.map((kind) => <option key={kind.value} value={kind.value}>{kind.label}</option>)}
        </select>
      </div>
      {current.planted_from === 'seed' ? (
        <div className="mb-3">
          <label className="form-label" htmlFor="planting-origin-packet">{labels.packet}</label>
          <select
            id="planting-origin-packet" name="planting[parent_seed_id]" className="form-select" value={current.parent_seed_id || ''}
            onChange={(event) => change({parent_seed_id: event.target.value || null})}
          >
            <option value="">{labels.no_packet}</option>
            {seeds.map((seed) => <option key={seed.id} value={seed.id}>{seed.name}</option>)}
          </select>
        </div>
      ) : <input type="hidden" name="planting[parent_seed_id]" value="" />}
      {current.planted_from === 'seedling' && (
        <>
          <div className="mb-3">
            <label className="form-label" htmlFor="planting-origin-source">{labels.source}</label>
            <select
              id="planting-origin-source" name="planting[seedling_attributes][source]" className="form-select"
              value={seedling.source || ''} onChange={setSeedling('source')}
            >
              <option value="">{labels.not_recorded}</option>
              {seedlingSources.map((source) => <option key={source.value} value={source.value}>{source.label}</option>)}
            </select>
          </div>
          <div className="mb-3">
            <label className="form-label" htmlFor="planting-origin-supplier">{labels.supplier}</label>
            <input
              id="planting-origin-supplier" name="planting[seedling_attributes][supplier]" className="form-control"
              value={seedling.supplier || ''} onChange={setSeedling('supplier')}
            />
          </div>
          <div className="mb-3">
            <label className="form-label" htmlFor="planting-origin-label">{labels.label_text}</label>
            <textarea
              id="planting-origin-label" name="planting[seedling_attributes][label_text]" className="form-control" rows="3"
              value={seedling.label_text || ''} onChange={setSeedling('label_text')}
            />
          </div>
        </>
      )}
    </fieldset>
  );
}
