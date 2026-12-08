import React, {useState} from 'react';

import {csrfToken} from '../api';
import {daysBefore, localToday} from '../dates';
import Modal from './Modal';
import WhenPicker from './WhenPicker';

// Recording what an animal weighs, as a dialog over its page: when it was weighed (the same Today, Yesterday or
// Enter date choice as recording a harvest) and what it weighed. Posts as an ordinary form to `url`, which sends
// the person back to the animal's weight section. `labels` is the wording from the server, and `units` the units
// it takes, the first being the one to offer.
export default function AnimalWeightDialog({url, label, title, labels, units, default_unit: defaultUnit}) {
  const [opened, setOpened] = useState(false);
  const today = localToday();
  const [when, setWhen] = useState('today');
  const [customDate, setCustomDate] = useState(today);
  const [quantity, setQuantity] = useState('');
  const [unit, setUnit] = useState(defaultUnit || units[0]);

  const weighedOn = {today, yesterday: daysBefore(today, 1), other: customDate}[when];
  const inFuture = weighedOn > today;

  const close = () => setOpened(false);

  return (
    <>
      <button type="button" className="btn btn-sm section-add" onClick={() => setOpened(true)}>{label}</button>
      {opened && (
        <Modal title={title} titleId="animal-weight-title" onClose={close} size="">
          <form action={url} method="post">
            <input type="hidden" name="authenticity_token" value={csrfToken()} />
            <input type="hidden" name="animal_weight[weighed_on]" value={weighedOn} />
            <div className="modal-body">
              <WhenPicker
                id="animal-weight"
                legend={labels.when}
                when={when}
                onWhen={setWhen}
                date={customDate}
                onDate={(event) => setCustomDate(event.target.value)}
                max={today}
                hint={weighedOn}
              />
              {inFuture && <p className="text-danger small mt-2 mb-0" role="alert">{labels.future}</p>}
              <div className="row mt-3">
                <div className="col-7">
                  <label className="form-label" htmlFor="animal-weight-quantity">{labels.quantity}</label>
                  <input
                    id="animal-weight-quantity"
                    name="animal_weight[weight_quantity]"
                    type="number"
                    className="form-control"
                    step="any"
                    min="0"
                    value={quantity}
                    onChange={(event) => setQuantity(event.target.value)}
                    required
                  />
                </div>
                <div className="col-5">
                  <label className="form-label" htmlFor="animal-weight-unit">{labels.unit}</label>
                  <select
                    id="animal-weight-unit"
                    name="animal_weight[weight_unit]"
                    className="form-select"
                    value={unit}
                    onChange={(event) => setUnit(event.target.value)}
                  >
                    {units.map((choice) => <option key={choice} value={choice}>{choice}</option>)}
                  </select>
                </div>
              </div>
            </div>
            <div className="modal-footer justify-content-between">
              <button type="button" className="btn btn-link" onClick={close}>{labels.cancel}</button>
              <button type="submit" className="btn btn-success" disabled={!quantity || inFuture}>{labels.save}</button>
            </div>
          </form>
        </Modal>
      )}
    </>
  );
}
