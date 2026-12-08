import React, {useState} from 'react';

import {daysBefore, formatDate, localToday} from '../dates';

export const WHEN_CHOICES = [['today', 'Today'], ['yesterday', 'Yesterday'], ['other', 'Enter date']];

// The state a WhenPicker needs, and the date it comes to: `date` is "2026-12-08", `inFuture` is whether a date typed
// under Enter date is after today. Spread `picker` into the WhenPicker.
export function useWhen() {
  const today = localToday();
  const [when, setWhen] = useState('today');
  const [customDate, setCustomDate] = useState(today);
  const date = {today, yesterday: daysBefore(today, 1), other: customDate}[when];
  const picker = {when, onWhen: setWhen, date: customDate, onDate: (event) => setCustomDate(event.target.value), max: today, hint: date};
  return {today, date, inFuture: date > today, picker};
}

// Today, Yesterday or Enter date, as pills with a date box under Enter date.
// `when` is today, yesterday or other; `date` is the date typed under other.
// `choices` can leave out Yesterday; `min` is the earliest date the box takes.
// `hint` is the date the current choice means, shown under the pills; `hideLegend`
// keeps the legend for screen readers only.
export default function WhenPicker({id, legend, when, onWhen, date, onDate, choices = WHEN_CHOICES, min, max, hint, hideLegend = false}) {
  return (
    <fieldset>
      <legend className={`crop-picker-label step-legend${hideLegend ? ' visually-hidden' : ''}`}>{legend}</legend>
      <div className="pill-choices">
        {choices.map(([choice, label]) => (
          <React.Fragment key={choice}>
            <input
              type="radio"
              className="visually-hidden"
              name={`${id}-when`}
              id={`${id}-when-${choice}`}
              checked={when === choice}
              onChange={() => onWhen(choice)}
              autoFocus={choice === 'today'}
            />
            <label className="pill-choice" htmlFor={`${id}-when-${choice}`}>{label}</label>
          </React.Fragment>
        ))}
      </div>
      {when === 'other' ? (
        <div className="mt-3">
          <label className="form-label" htmlFor={`${id}-date`}>Date</label>
          <input
            id={`${id}-date`}
            type="date"
            className="form-control when-date"
            value={date}
            min={min}
            max={max}
            onChange={onDate}
            required
            autoFocus
          />
        </div>
      ) : (
        <p className="step-hint">{hint && formatDate(hint)}</p>
      )}
    </fieldset>
  );
}
