import {render, screen} from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import {beforeEach, describe, expect, it, vi} from 'vitest';

import AnimalWeightDialog from './AnimalWeightDialog';

const labels = {
  when: 'When did you weigh them?', quantity: 'Weight', unit: 'Unit', cancel: 'Cancel', save: 'Save weight',
  future: 'Weights are for today or earlier.',
};

function setup(props = {}) {
  return render(<AnimalWeightDialog url="/domesticated_animals/1/weights" label="Record weight" title="Record Clover's weight"
    labels={labels} units={['kg', 'g', 'lb', 'oz']} default_unit="g" {...props} />);
}

async function openDialog() {
  setup();
  await userEvent.click(screen.getByRole('button', {name: 'Record weight'}));
}

const weighedOn = () => document.querySelector('input[name="animal_weight[weighed_on]"]').value;

describe('AnimalWeightDialog', () => {
  beforeEach(() => {
    vi.useFakeTimers({toFake: ['Date']});
    vi.setSystemTime(new Date(2026, 11, 8, 12));
  });

  it('is closed until asked for', () => {
    setup();
    expect(screen.queryByRole('dialog')).toBeNull();
  });

  it('opens a dialog', async () => {
    await openDialog();
    expect(screen.getByRole('dialog', {name: "Record Clover's weight"})).toBeTruthy();
  });

  it('weighs today by default', async () => {
    await openDialog();
    expect(weighedOn()).toBe('2026-12-08');
  });

  it('can say yesterday', async () => {
    await openDialog();
    await userEvent.click(screen.getByLabelText('Yesterday'));
    expect(weighedOn()).toBe('2026-12-07');
  });

  it('can take another date', async () => {
    await openDialog();
    await userEvent.click(screen.getByLabelText('Enter date'));
    await userEvent.clear(screen.getByLabelText('Date'));
    await userEvent.type(screen.getByLabelText('Date'), '2026-11-01');
    expect(weighedOn()).toBe('2026-11-01');
  });

  it('offers the unit last used', async () => {
    await openDialog();
    expect(screen.getByLabelText('Unit').value).toBe('g');
  });

  it('cannot be saved without a weight', async () => {
    await openDialog();
    expect(screen.getByRole('button', {name: 'Save weight'}).disabled).toBe(true);
  });

  it('can be saved with a weight', async () => {
    await openDialog();
    await userEvent.type(screen.getByLabelText('Weight'), '900');
    expect(screen.getByRole('button', {name: 'Save weight'}).disabled).toBe(false);
  });

  it('closes on cancel', async () => {
    await openDialog();
    await userEvent.click(screen.getByRole('button', {name: 'Cancel'}));
    expect(screen.queryByRole('dialog')).toBeNull();
  });
});
