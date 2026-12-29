import React, {useRef, useState} from 'react';

import CropPicker from './CropPicker';
import Modal from './Modal';
import Steps from './Steps';
import RecordHarvestModal from './RecordHarvestModal';
import SaveSeedsModal from './SaveSeedsModal';
import SeedBarcodeScanner, {canScanBarcode} from './SeedBarcodeScanner';
import {getJson} from '../api';
import {queueSeedSuccess} from '../site/flash_messages';

// What can be done to a planting from a page that is not about one planting,
// like the home page: the question to ask, and the dialog that does it.
const BIG_TILES = 12; // up to this many plantings get big tiles, more get small ones

// Where seeds that were not saved from one of your plants can have come from;
// the keys are SaveSeedsModal's SOURCES.
const SOURCE_TILES = [
  {key: 'bought', icon: 'shopping-basket', name: 'Seeds I bought'},
  {key: 'catalogue', icon: 'book-open', name: 'Ordered from a seed catalogue'},
  {key: 'seedbank', icon: 'landmark', name: 'From a seed bank or library'},
  {key: 'traded', icon: 'exchange-alt', name: 'Traded with someone'},
  {key: 'other', icon: 'question', name: 'Somewhere else, or not sure'},
];

// The plantings of a crop, or of any variety of it: a planting says which crops it is a kind of.
const plantingsOf = (crop, list) => list.filter((candidate) => (candidate.crop.ancestor_ids || [candidate.crop.id]).includes(crop.id));

const ACTIONS = {
  harvest: {title: 'What did you harvest?', hint: 'These are your plantings. Choose the one you harvested from, or Something else for anything not listed.', elseTitle: 'What else did you harvest?', Dialog: RecordHarvestModal},
  seeds: {title: 'Which plant are you saving seeds from?', hint: 'Choose the plant you saved the seeds from.', elseTitle: 'Which seeds are you adding?', Dialog: SaveSeedsModal},
};

// One of the plantings to choose from: its photo, the crop, the garden and whether it is ready.
function PlantingTile({candidate, onChoose}) {
  return (
    <button type="button" className="planting-tile" onClick={() => onChoose(candidate)}>
      {candidate.thumbnail && <img src={candidate.thumbnail} alt="" className="planting-tile-photo" />}
      <span className="planting-tile-name">{candidate.crop.name}</span>
      {candidate.garden && <span className="planting-tile-garden">{candidate.garden}</span>}
      {candidate.ready && <span className="badge text-bg-success">ready</span>}
    </button>
  );
}

// Asks which of your plantings you mean (or, for seeds, where they came from),
// then opens the usual dialog (recording a harvest, or saving seeds); once
// saved the page reloads.
//
// plantings: [{id, url, planted_at, ready, thumbnail, garden, crop: {id, name}}], what is growing,
// with what is ready to pick first.
// crop: {id, name}, when the crop is already known: only its plantings are offered, and
// the crop is not asked for again.
export default function PlantingFlow({action, plantings: all, crop: knownCrop, onClose}) {
  const plantings = knownCrop ? all.filter((candidate) => candidate.crop.id === knownCrop.id) : all;
  const [planting, setPlanting] = useState(null);
  const [somethingElse, setElse] = useState(action === 'harvest' && !!knownCrop && plantings.length === 0); // a crop that is not one of the plantings
  const [fromPlanting, setFromPlanting] = useState(false); // seeds: yes, they were saved from one of the plantings
  const [source, setSource] = useState(null); // seeds: where the ones that were not saved from a plant came from
  const [choosingBoughtCrop, setChoosingBoughtCrop] = useState(false);
  const [scannedSeed, setScannedSeed] = useState(null);
  const [matchedCrop, setMatchedCrop] = useState(null);
  const [barcode, setBarcode] = useState('');
  const [lookupError, setLookupError] = useState(false);
  const [noBarcodeMatch, setNoBarcodeMatch] = useState(false);
  const barcodeLookupId = useRef(0);
  const [chosenCrop, setCrop] = useState(null); // the crop chosen with no planting
  const [searched, setSearched] = useState(null); // a harvest: the crop searched for, while choosing which of its plantings
  const crop = chosenCrop || (somethingElse && (source !== 'bought' || choosingBoughtCrop) ? knownCrop : null);
  const {title, hint, elseTitle, Dialog} = ACTIONS[action];

  // Back out of the crop's dialog, to the step before it.
  function backFromCrop() {
    setCrop(null);
    if (knownCrop && source === 'bought') {
      setChoosingBoughtCrop(false);
      return;
    }
    if (knownCrop) {
      setElse(false);
      setSource(null);
    }
  }

  // The steps before the dialog's own, so the progress shows the whole way through.
  const choose = somethingElse ? 'Which crop?' : 'Which plant?';
  const lead = action === 'seeds' ? ['Where from?', ...(source === 'bought' ? ['Barcode'] : []), ...(source === 'bought' && knownCrop ? [] : [choose])] : [choose];
  const stepsBefore = (current) => <Steps steps={[...lead, ...(Dialog.STEPS || [])]} current={current} />;
  const searchedPlantings = searched ? plantingsOf(searched, plantings) : [];
  // A crop with none of their plantings goes straight to the harvest; one with some asks which first.
  const chooseSearched = (chosen) => (plantingsOf(chosen, plantings).length === 0 ? setCrop(chosen) : setSearched(chosen));
  const askingSource = action === 'seeds' && !fromPlanting && !somethingElse; // seeds start with: from a plant of yours?

  function clearBarcodeMatch() {
    barcodeLookupId.current += 1;
    setScannedSeed(null);
    setMatchedCrop(null);
    setNoBarcodeMatch(false);
    setLookupError(false);
  }

  async function findBarcode(code) {
    const trimmedCode = code.trim();
    const lookupId = ++barcodeLookupId.current;
    setBarcode(trimmedCode);
    setScannedSeed(null);
    setMatchedCrop(null);
    setLookupError(false);
    setNoBarcodeMatch(false);
    try {
      const {ok, data} = await getJson(`/seeds/barcode_match.json?barcode=${encodeURIComponent(trimmedCode)}${knownCrop ? `&crop_id=${knownCrop.id}` : ''}`);
      if (lookupId !== barcodeLookupId.current) return;
      if (!ok) throw new Error('lookup failed');
      setScannedSeed({...data.seed, barcode: trimmedCode});
      setMatchedCrop(data.seed.crop || null);
      setNoBarcodeMatch(Object.keys(data.seed).length === 0);
      setChoosingBoughtCrop(true);
    } catch (_) {
      if (lookupId === barcodeLookupId.current) setLookupError(true);
    }
  }

  return (
    <>
      {askingSource && !planting && !crop && (
        <Modal title="Where did these seeds come from?" titleId="seeds-source-title" onClose={onClose}>
          <div className="modal-body">
            {stepsBefore(1)}
            <div className="planting-tiles">
              <button type="button" className="planting-tile" onClick={() => setFromPlanting(true)}>
                <i className="fas fa-seedling planting-tile-photo" aria-hidden="true" />
                <span className="planting-tile-name">Seeds I saved from my plants</span>
              </button>
              {SOURCE_TILES.map(({key, icon, name}) => (
                <button key={key} type="button" className="planting-tile" onClick={() => { setSource(key); setElse(true); }}>
                  <i className={`fas fa-${icon} planting-tile-photo`} aria-hidden="true" />
                  <span className="planting-tile-name">{name}</span>
                </button>
              ))}
            </div>
          </div>
          <div className="modal-footer">
            <button type="button" className="btn btn-link" onClick={onClose}>Cancel</button>
          </div>
        </Modal>
      )}
      {!askingSource && !planting && !somethingElse && !crop && !searched && (
        <Modal title={title} titleId={`${action}-picker-title`} onClose={onClose}>
          <div className="modal-body">
            {stepsBefore(lead.length)}
            {action === 'harvest' && !knownCrop && (
              <div className="mb-4">
                <CropPicker id="harvest-crop" label="Which crop did you harvest?" onChoose={chooseSearched} />
              </div>
            )}
            {plantings.length === 0 && <p>You have nothing growing yet.</p>}
            {plantings.length > 0 && <p>{hint}</p>}
            <fieldset className={`planting-tiles${plantings.length > BIG_TILES ? ' planting-tiles-small' : ''}`}>
              <legend className="visually-hidden">Your plantings</legend>
              {action === 'harvest' && (
                <button type="button" className="planting-tile planting-tile-other" onClick={() => setElse(true)}>
                  <i className="fas fa-plus planting-tile-photo" aria-hidden="true" />
                  <span className="planting-tile-name">Something else</span>
                </button>
              )}
              {plantings.map((candidate) => <PlantingTile key={candidate.id} candidate={candidate} onChoose={setPlanting} />)}
            </fieldset>
          </div>
          <div className="modal-footer">
            {action === 'seeds' && <button type="button" className="btn btn-link" onClick={() => setFromPlanting(false)}>Back</button>}
            <button type="button" className="btn btn-link" onClick={onClose}>Cancel</button>
          </div>
        </Modal>
      )}
      {searched && !crop && !planting && (
        <Modal title={`Which ${searched.name} did you harvest?`} titleId="harvest-searched-title" onClose={onClose}>
          <div className="modal-body">
            {stepsBefore(lead.length)}
            <div className="mb-4">
              <CropPicker id="harvest-searched-crop" label="Not the right crop? Search for another" autoFocus={false} onChoose={chooseSearched} />
            </div>
            <p>These are your plantings of {searched.name}, including its varieties. Choose the one you harvested from, or None of these if it is not one of them.</p>
            <fieldset className={`planting-tiles${searchedPlantings.length > BIG_TILES ? ' planting-tiles-small' : ''}`}>
              <legend className="visually-hidden">Your plantings of {searched.name}</legend>
              <button type="button" className="planting-tile planting-tile-other" onClick={() => setCrop(searched)}>
                <i className="fas fa-plus planting-tile-photo" aria-hidden="true" />
                <span className="planting-tile-name">None of these</span>
              </button>
              {searchedPlantings.map((candidate) => <PlantingTile key={candidate.id} candidate={candidate} onChoose={setPlanting} />)}
            </fieldset>
          </div>
          <div className="modal-footer">
            <button type="button" className="btn btn-link" onClick={() => setSearched(null)}>Back</button>
            <button type="button" className="btn btn-link" onClick={onClose}>Cancel</button>
          </div>
        </Modal>
      )}
      {somethingElse && !crop && (
        <Modal title={elseTitle} titleId={`${action}-else-title`} onClose={onClose}>
          <div className="modal-body">
            {stepsBefore(source === 'bought' && !choosingBoughtCrop && !knownCrop ? lead.length - 1 : lead.length)}
            {source === 'bought' && !choosingBoughtCrop ? (
              <form className="crop-picker" noValidate onSubmit={(event) => { event.preventDefault(); if (/^[0-9]{12,13}$/.test(barcode.trim())) findBarcode(barcode); }}>
                <label htmlFor="bought-seeds-barcode" className="crop-picker-label">Got a barcode?</label>
                {canScanBarcode() && <SeedBarcodeScanner onDetected={findBarcode} />}
                <input id="bought-seeds-barcode" type="text" inputMode="numeric" pattern="[0-9]{12,13}" maxLength={13}
                  placeholder="Optional - if we know the packet, we can prefill the facts"
                  className="form-control mt-2" value={barcode} onChange={(event) => { clearBarcodeMatch(); setBarcode(event.target.value); }} />
                <button type="submit" className="btn btn-outline-secondary mt-2" disabled={!/^[0-9]{12,13}$/.test(barcode.trim())}>Look up barcode</button>
                {lookupError && <p role="alert">Could not look up this barcode. You can choose the crop in the next step.</p>}
              </form>
            ) : matchedCrop && source === 'bought' ? (
              <div className="crop-picker">
                <label htmlFor="bought-seeds-crop" className="crop-picker-label">Which crop?</label>
                <input id="bought-seeds-crop" className="form-control" value={matchedCrop.name} readOnly />
                <button type="button" className="btn btn-link mt-2" onClick={() => setMatchedCrop(null)}>Choose another crop</button>
              </div>
            ) : (
              <>
                {source === 'bought' && noBarcodeMatch && (
                  <div className="alert alert-info" role="status">
                    We could not find this barcode in our data. You can choose the crop below. You might also like to use the{' '}
                    <a href={`https://world.openproductsfacts.org/cgi/product.pl?type=search_or_add&action=display&code=${encodeURIComponent(barcode)}`} target="_blank" rel="noopener noreferrer">Open Products Facts app</a>{' '}
                    to capture packet photos and facts.
                  </div>
                )}
                <CropPicker
                  id={`${action}-else-crop`}
                  label="Which crop?"
                  placeholder="Start typing a crop name"
                  onChoose={(chosen) => {
                    setCrop(chosen);
                    if (barcode && source === 'bought') setScannedSeed({barcode});
                  }}
                />
              </>
            )}
          </div>
          <div className="modal-footer">
            <button type="button" className="btn btn-link" onClick={() => {
              if (source === 'bought' && choosingBoughtCrop) setChoosingBoughtCrop(false);
              else { clearBarcodeMatch(); setBarcode(''); setElse(false); setSource(null); setChoosingBoughtCrop(false); }
            }}>Back</button>
            {source === 'bought' && !choosingBoughtCrop && <button type="button" className="btn btn-primary" onClick={() => setChoosingBoughtCrop(true)}>Next</button>}
            {source === 'bought' && choosingBoughtCrop && matchedCrop && <button type="button" className="btn btn-primary" onClick={() => setCrop(matchedCrop)}>Next</button>}
          </div>
        </Modal>
      )}
      {crop && <Dialog crop={crop} source={action === 'seeds' ? source : undefined} scannedSeed={scannedSeed} showBarcodeScanner={false} lead={lead} onBack={action === 'harvest' && plantings.length === 0 ? undefined : backFromCrop} onClose={onClose} onSaved={(seed) => { if (action === 'seeds') queueSeedSuccess(seed); window.location.reload(); }} />}
      {planting && (
        <Dialog planting={planting} lead={lead} onBack={() => setPlanting(null)} onClose={onClose} onSaved={(seed) => { if (action === 'seeds') queueSeedSuccess(seed); window.location.reload(); }} />
      )}
    </>
  );
}
