import React, {useEffect, useRef, useState} from 'react';

import {getJson, postJson} from '../api';
import {errorMessages} from '../errors';
import Modal from './Modal';
import SeedBarcodeScanner, {canScanBarcode} from './SeedBarcodeScanner';
import Steps from './Steps';

const SOURCES = {
  saved: 'my own seed saving',
  bought: 'retail outlet',
  catalogue: 'seed catalogue',
  seedbank: 'seed bank or similar institution',
  traded: 'traded from another person',
  other: 'other/unknown',
};
const STEPS = ['How many?', 'Trade?', 'Any notes?'];
const QUICK_AMOUNTS = [10, 50, 100, 500, 1000];
const TRADE_LABELS = {nowhere: 'Not for trade', locally: 'Locally', nationally: 'Nationally', internationally: 'Internationally'};
const tradeLabel = (value) => TRADE_LABELS[value] || value;
const PACKET_FIELDS = ['variety', 'brand', 'batch_number', 'organic', 'gmo', 'heirloom', 'hardiness', 'row_spacing', 'how_to_sow',
  'germination_days_min', 'germination_days_max', 'days_until_maturity_min', 'days_until_maturity_max', 'sow_months'];
const LOOKUP_FIELDS = [...PACKET_FIELDS, 'quantity'];

// Saving seeds from a planting, as a dialog over the garden list, in steps like
// the record harvest dialog: about how many, whether to offer them for trade,
// then any notes. The crop is the planting's and the date is today; the rest
// (organic, source and so on) can be filled in later on the seed itself.
// It loads those, and the choices, from /plantings/:slug/seeds/new.json, saves with
// POST /seeds.json, and hands the new seed's link to onSaved, so the page is never left.
//
// Without a planting, give it a crop instead, and where the seeds came from as
// source (a key of SOURCES, or the value it stands for; saved unless said). The form comes from /seeds/new.json?crop_id=.
export default function SaveSeedsModal({planting, crop: chosenCrop, iconUrl, lead = [], source: knownSource, scannedSeed, showBarcodeScanner = true, flashOnReload = false, onBack, onClose, onSaved}) {
  const crop = chosenCrop || planting.crop;
  const [form, setForm] = useState(null); // {crop, parent_planting_id, saved_at, tradable_to_values, location, settings_url}
  const [values, setValues] = useState(null);
  const formUrl = planting ? `${planting.url}/seeds/new.json` : `/seeds/new.json?crop_id=${crop.id}`;
  const [step, setStep] = useState(1);
  const [loadError, setLoadError] = useState(false);
  const [saving, setSaving] = useState(false);
  const [errors, setErrors] = useState([]);
  const [scanError, setScanError] = useState(false);
  const appliedFields = useRef(new Set());
  const editedFields = useRef(new Set());
  const baseValues = useRef({});
  const lookupId = useRef(0);

  useEffect(() => {
    const controller = new AbortController();
    (async () => {
      try {
        const {ok, data} = await getJson(formUrl, {signal: controller.signal});
        if (!ok) throw new Error('load failed');
        setForm(data);
        baseValues.current = {quantity: '', variety: data.variety || '', brand: ''};
        appliedFields.current = new Set(LOOKUP_FIELDS.filter((field) => scannedSeed?.[field] != null));
        setValues({quantity: scannedSeed?.quantity ?? '', variety: data.variety || '', tradable_to: 'nowhere', description: '', brand: '', barcode: '', source: SOURCES[knownSource] || knownSource || SOURCES.saved,
          ...Object.fromEntries(PACKET_FIELDS.filter((field) => scannedSeed?.[field] != null).map((field) => [field, scannedSeed[field]])),
          ...(scannedSeed?.barcode ? {barcode: scannedSeed.barcode} : {})});
      } catch (error) {
        if (error.name !== 'AbortError') setLoadError(true);
      }
    })();
    return () => controller.abort();
  }, [formUrl]);

  const set = (field) => (event) => {
    editedFields.current.add(field);
    appliedFields.current.delete(field);
    setValues((current) => ({...current, [field]: event.target.value}));
  };

  const amount = () => (values.quantity === '' ? 'Not sure' : `About ${Number(values.quantity).toLocaleString()}`);

  async function onBarcode(barcode) {
    const requestId = ++lookupId.current;
    const previousFields = appliedFields.current;
    appliedFields.current = new Set();
    setValues((current) => {
      const next = {...current, barcode};
      previousFields.forEach((field) => {
        if (Object.hasOwn(baseValues.current, field)) next[field] = baseValues.current[field];
        else delete next[field];
      });
      return next;
    });
    setScanError(false);
    try {
      const {ok, data} = await getJson(`/seeds/barcode_match.json?barcode=${encodeURIComponent(barcode)}&crop_id=${crop.id}`);
      if (requestId !== lookupId.current) return;
      if (!ok) throw new Error('lookup failed');
      setValues((current) => {
        if (current.barcode !== barcode) return current;
        const fields = LOOKUP_FIELDS.filter((field) => data.seed?.[field] != null && !editedFields.current.has(field));
        appliedFields.current = new Set(fields);
        const details = Object.fromEntries(fields.map((field) => [field, data.seed[field]]));
        return {...current, ...details};
      });
    } catch (_) {
      if (requestId === lookupId.current) setScanError(true);
    }
  }

  // Each step's button goes on to the next; the last one saves.
  async function save(event) {
    event.preventDefault();
    if (step < STEPS.length) {
      setStep(step + 1);
      return;
    }
    setSaving(true);
    setErrors([]);
    try {
      const {ok, status, data} = await postJson(flashOnReload ? '/seeds.json?show_seed_flash=1' : '/seeds.json', {
        seed: {crop_id: crop.id, parent_planting_id: form.parent_planting_id, saved_at: form.saved_at,
          quantity: values.quantity, variety: values.variety, tradable_to: values.tradable_to, description: values.description, source: values.source,
          ...Object.fromEntries(PACKET_FIELDS.filter((field) => values[field] != null).map((field) => [field, values[field]])),
          ...(values.source === SOURCES.bought ? {brand: values.brand, barcode: values.barcode} : {})},
      });
      if (ok) {
        onSaved(data.seed); // closes this dialog
        return;
      }
      setErrors(errorMessages(status, data, {signedOut: 'Please sign in again to save these seeds.'}));
    } catch (error) {
      setErrors(['Couldn\'t reach the server. Please try again.']);
    }
    setSaving(false);
  }

  const title = (
    <>
      {iconUrl && <img src={iconUrl} alt="" className="modal-title-icon" />}
      Save {crop.name} seeds
    </>
  );

  const change = (toStep, what) => (
    <button type="button" className="btn btn-sm btn-outline-secondary ms-3" onClick={() => setStep(toStep)} disabled={saving}>
      <i className="fas fa-edit" aria-hidden="true" /> Change<span className="visually-hidden"> {what}</span>
    </button>
  );

  return (
    <Modal title={title} titleId={`save-seeds-title-${crop.id}`} onClose={onClose}>
      {loadError && (
        <div className="modal-body">
          <div className="alert alert-danger mb-0" role="alert">Couldn&rsquo;t load the seed form. Please close this and try again.</div>
        </div>
      )}
      {!loadError && !values && (
        <div className="modal-body" role="status"><i className="fas fa-spinner fa-spin" aria-hidden="true" /> Loading…</div>
      )}
      {values && (
        <form onSubmit={save}>
          <div className="modal-body plant-dialog-body">
            <Steps steps={[...lead, ...STEPS]} current={lead.length + step} />
            {errors.length > 0 && (
              <div className="alert alert-danger" role="alert">
                <i className="fas fa-exclamation-triangle" aria-hidden="true" />{' '}
                <strong>That didn&rsquo;t save.</strong>
                <ul className="mb-0">{errors.map((message) => <li key={message}>{message}</li>)}</ul>
                <span>What you entered is kept, so you can press Save seeds to try again.</span>
              </div>
            )}

            {step > 1 && (
              <div className="crop-confirm mb-4">
                <dl className="crop-confirm-details">
                  <dt>Crop</dt>
                  <dd>{crop.name}{values.variety && ` (${values.variety})`}</dd>
                  <dt>Amount</dt>
                  <dd>{amount()}{change(1, 'amount')}</dd>
                  {step > 2 && (
                    <>
                      <dt>Trade</dt>
                      <dd>{tradeLabel(values.tradable_to)}{change(2, 'trade')}</dd>
                    </>
                  )}
                </dl>
              </div>
            )}

            {step === 1 && (
              <div className="crop-picker">
                {showBarcodeScanner && values.source === SOURCES.bought && canScanBarcode() && (
                  <div className="mb-3">
                    <SeedBarcodeScanner locale={form.locale} onDetected={onBarcode} />
                    {scanError && <p role="alert">Could not look up this barcode. You can still enter the packet details yourself.</p>}
                  </div>
                )}
                <label htmlFor="save-seeds-quantity" className="crop-picker-label">About how many seeds?</label>
                <div className="crop-picker-field">
                  <i className="fas fa-seedling crop-picker-icon" aria-hidden="true" />
                  <input
                    id="save-seeds-quantity"
                    type="number"
                    min="0"
                    step="1"
                    inputMode="numeric"
                    className="crop-picker-input"
                    placeholder="A rough number"
                    aria-describedby="save-seeds-hint"
                    value={values.quantity}
                    onChange={set('quantity')}
                    autoFocus
                  />
                </div>
                <div id="save-seeds-hint" className="crop-picker-hint">An estimate is fine. Leave it blank if you are not sure.</div>
                <div className="pill-choices mt-3">
                  {QUICK_AMOUNTS.map((number) => (
                    <button
                      key={number}
                      type="button"
                      className={`pill-choice${Number(values.quantity) === number ? ' pill-choice-selected' : ''}`}
                       onClick={() => { editedFields.current.add('quantity'); appliedFields.current.delete('quantity'); setValues((current) => ({...current, quantity: String(number)})); }}
                    >
                      About {number.toLocaleString()}
                    </button>
                  ))}
                </div>
              </div>
            )}

            {step === 2 && (
              <fieldset>
                <legend className="crop-picker-label step-legend">Would you like to offer them for trade?</legend>
                <div className="pill-choices">
                  {form.tradable_to_values.map((choice) => (
                    <React.Fragment key={choice}>
                      <input
                        type="radio"
                        className="visually-hidden"
                        name="save-seeds-trade"
                        id={`save-seeds-trade-${choice}`}
                        checked={values.tradable_to === choice}
                        onChange={() => setValues((current) => ({...current, tradable_to: choice}))}
                        autoFocus={choice === values.tradable_to}
                      />
                      <label className="pill-choice" htmlFor={`save-seeds-trade-${choice}`}>{tradeLabel(choice)}</label>
                    </React.Fragment>
                  ))}
                </div>
                <p className="step-hint">
                  {values.tradable_to === 'nowhere' && 'They stay in your seed stash. You can offer them for trade later.'}
                  {values.tradable_to !== 'nowhere' && form.location && `Offered from ${form.location}.`}
                  {values.tradable_to !== 'nowhere' && !form.location && (
                    <>
                      Trading goes by where you are, and you have not set your location.{' '}
                      <a href={form.settings_url} target="_blank" rel="noopener noreferrer">Set your location</a>
                    </>
                  )}
                </p>
              </fieldset>
            )}

            {step === 3 && (
              <div>
                <div className="mb-3">
                  <label htmlFor="save-seeds-variety" className="form-label">Variety (optional)</label>
                  <input id="save-seeds-variety" type="text" className="form-control" maxLength={100} value={values.variety} onChange={set('variety')} />
                </div>
                {values.source === SOURCES.bought && (
                  <div className="row mb-3">
                    <div className="col-md-6">
                      <label htmlFor="save-seeds-brand" className="form-label">Brand (optional)</label>
                      <input id="save-seeds-brand" type="text" className="form-control" maxLength={100} value={values.brand} onChange={set('brand')} />
                    </div>
                    <div className="col-md-6">
                      <label htmlFor="save-seeds-barcode" className="form-label">Barcode (optional)</label>
                      <input id="save-seeds-barcode" type="text" className="form-control" inputMode="numeric" pattern="[0-9]{12,13}" title="Enter a 12- or 13-digit GTIN" maxLength={13} value={values.barcode} onChange={set('barcode')} />
                    </div>
                  </div>
                )}
                <label className="crop-picker-label" htmlFor="save-seeds-notes">Any notes?</label>
                <textarea
                  id="save-seeds-notes"
                  className="form-control"
                  rows="3"
                  placeholder="Optional. Which plants they came from, how they were dried."
                  value={values.description}
                  onChange={set('description')}
                  // Enter is a new line here, so Ctrl or Cmd with Enter saves.
                  onKeyDown={(event) => {
                    if (event.key === 'Enter' && (event.ctrlKey || event.metaKey)) {
                      event.preventDefault();
                      event.currentTarget.form.requestSubmit();
                    }
                  }}
                  autoFocus
                />
              </div>
            )}
          </div>
          <div className="modal-footer">
            {step > 1 && <button type="button" className="btn btn-link" onClick={() => setStep(step - 1)} disabled={saving}>Back</button>}
            {step === 1 && onBack && <button type="button" className="btn btn-link" onClick={onBack} disabled={saving}>Back</button>}
            {step < STEPS.length && <button type="submit" className="btn btn-success btn-plant">Next</button>}
            {step === STEPS.length && (
              <button type="submit" className="btn btn-success btn-plant" disabled={saving} aria-busy={saving}>
                {saving ? <><i className="fas fa-spinner fa-spin" aria-hidden="true" /> Saving…</> : 'Save seeds'}
              </button>
            )}
          </div>
        </form>
      )}
    </Modal>
  );
}

// Shown with the steps before it, in the picker that opens it.
SaveSeedsModal.STEPS = STEPS;
