import React, {useState} from 'react';

import {csrfToken} from '../api';
import Modal from './Modal';
import WhenPicker, {useWhen} from './WhenPicker';

// Recording the eggs an animal laid, as a dialog over its page: when (the same Today, Yesterday or Enter date choice
// as recording a weight or a harvest) and how many, one unless you say otherwise. Posts as an ordinary form to `url`,
// which sends the person back to the animal's eggs. `labels` is the wording from the server, and `max` the most eggs
// one day takes.
export default function AnimalEggsDialog({url, label, title, labels, max}) {
  const [opened, setOpened] = useState(false);
  const {date: laidOn, inFuture, picker} = useWhen();
  const [quantity, setQuantity] = useState('1');

  const close = () => setOpened(false);

  return (
    <>
      <button type="button" className="btn btn-sm section-add" onClick={() => setOpened(true)}>{label}</button>
      {opened && (
        <Modal title={title} titleId="animal-eggs-title" onClose={close} size="">
          <form action={url} method="post">
            <input type="hidden" name="authenticity_token" value={csrfToken()} />
            <input type="hidden" name="animal_egg[laid_on]" value={laidOn} />
            <div className="modal-body">
              <WhenPicker id="animal-eggs" legend={labels.when} {...picker} />
              {inFuture && <p className="text-danger small mt-2 mb-0" role="alert">{labels.future}</p>}
              <div className="mt-3">
                <label className="form-label" htmlFor="animal-eggs-quantity">{labels.quantity}</label>
                <input
                  id="animal-eggs-quantity"
                  name="animal_egg[quantity]"
                  type="number"
                  className="form-control"
                  step="1"
                  min="1"
                  max={max}
                  value={quantity}
                  onChange={(event) => setQuantity(event.target.value)}
                  required
                />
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
