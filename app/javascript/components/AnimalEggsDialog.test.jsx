import {render, screen} from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import {beforeEach, describe, expect, it, vi} from 'vitest';

import AnimalEggsDialog from './AnimalEggsDialog';

const labels = {when: 'When did it lay them?', quantity: 'How many eggs?', cancel: 'Cancel', save: 'Save eggs', future: 'Not the future.'};

async function openDialog() {
  render(<AnimalEggsDialog url="/domesticated_animals/1/eggs" label="Record eggs" title="Record Clover's eggs" labels={labels} max={12} />);
  await userEvent.click(screen.getByRole('button', {name: 'Record eggs'}));
}

const laidOn = () => document.querySelector('input[name="animal_egg[laid_on]"]').value;

describe('AnimalEggsDialog', () => {
  beforeEach(() => {
    vi.useFakeTimers({toFake: ['Date']});
    vi.setSystemTime(new Date(2026, 11, 8, 12));
  });

  it('opens a dialog', async () => {
    await openDialog();
    expect(screen.getByRole('dialog', {name: "Record Clover's eggs"})).toBeTruthy();
  });

  it('asks for one egg by default', async () => {
    await openDialog();
    expect(screen.getByLabelText('How many eggs?').value).toBe('1');
  });

  it('takes no more than the most', async () => {
    await openDialog();
    expect(screen.getByLabelText('How many eggs?').max).toBe('12');
  });

  it('lays today by default', async () => {
    await openDialog();
    expect(laidOn()).toBe('2026-12-08');
  });

  it('can say yesterday', async () => {
    await openDialog();
    await userEvent.click(screen.getByLabelText('Yesterday'));
    expect(laidOn()).toBe('2026-12-07');
  });

  it('cannot be saved without a number', async () => {
    await openDialog();
    await userEvent.clear(screen.getByLabelText('How many eggs?'));
    expect(screen.getByRole('button', {name: 'Save eggs'}).disabled).toBe(true);
  });

  it('closes on cancel', async () => {
    await openDialog();
    await userEvent.click(screen.getByRole('button', {name: 'Cancel'}));
    expect(screen.queryByRole('dialog')).toBeNull();
  });
});
