import {act, render, screen} from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import {beforeEach, describe, expect, it, vi} from 'vitest';

import PlantingPicker from './PlantingPicker';
import PlantingFlow from './PlantingFlow';

vi.mock('./CropPicker', () => ({
  default: ({onChoose}) => (
    <>
      <button type="button" onClick={() => onChoose({id: 9, name: 'Kale'})}>Choose Kale</button>
      <button type="button" onClick={() => onChoose({id: 5, name: 'Tomato'})}>Choose Tomato</button>
    </>
  ),
}));

vi.mock('./RecordHarvestModal', () => ({
  default: ({planting, crop}) => <div role="dialog" aria-label={`Harvest ${(planting || {crop}).crop.name}`} />,
}));
vi.mock('./SaveSeedsModal', () => ({
  default: ({planting, crop, scannedSeed}) => <div role="dialog" aria-label={`Seeds ${(planting?.crop || crop).name}`} data-barcode={scannedSeed?.barcode} data-sow-months={scannedSeed?.sow_months?.join(',')} />,
}));

const plantings = [
  {id: 1, crop: {name: 'Tomato'}, ready: true},
  {id: 2, crop: {name: 'Kale'}, ready: false},
];

async function open(action, list = plantings) {
  render(<PlantingPicker action={action} label="Go" plantings={list} />);
  await userEvent.click(screen.getByRole('button', {name: 'Go'}));
}

describe('PlantingPicker', () => {
  it('starts closed', () => {
    render(<PlantingPicker action="harvest" label="Go" plantings={plantings} />);
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });

  it('asks what was harvested', async () => {
    await open('harvest');
    expect(screen.getByRole('dialog', {name: 'What did you harvest?'})).toBeInTheDocument();
  });

  it('asks if the seeds were saved from a plant', async () => {
    await open('seeds');
    expect(screen.getByRole('dialog', {name: 'Where did these seeds come from?'})).toBeInTheDocument();
  });

  it('asks which plant to save seeds from', async () => {
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I saved from my plants'}));
    expect(screen.getByRole('dialog', {name: 'Which plant are you saving seeds from?'})).toBeInTheDocument();
  });

  it('lists the plantings', async () => {
    await open('harvest');
    expect(screen.getAllByRole('button', {name: /^(Tomato|Kale)/})).toHaveLength(2);
  });

  it('shows the garden', async () => {
    await open('seeds', [{id: 1, crop: {name: 'Tomato'}, garden: 'Back bed'}]);
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I saved from my plants'}));
    expect(screen.getByText('Back bed')).toBeInTheDocument();
  });

  it('offers something else when harvesting', async () => {
    await open('harvest');
    expect(screen.getByRole('button', {name: 'Something else'})).toBeInTheDocument();
  });

  it('lets you search for the crop that was harvested', async () => {
    await open('harvest');
    await userEvent.click(screen.getByRole('button', {name: 'Choose Kale'}));
    expect(screen.getByRole('dialog', {name: 'Harvest Kale'})).toBeInTheDocument();
  });

  it('does not offer a crop search when saving seeds from a plant', async () => {
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I saved from my plants'}));
    expect(screen.queryByRole('button', {name: 'Choose Kale'})).not.toBeInTheDocument();
  });

  it('stays in the dialog for a crop that is not in the list', async () => {
    await open('harvest');
    await userEvent.click(screen.getByRole('button', {name: 'Something else'}));
    await userEvent.click(screen.getByRole('button', {name: 'Choose Kale'}));
    expect(screen.getByRole('dialog', {name: 'Harvest Kale'})).toBeInTheDocument();
  });

  it('asks for the crop when the seeds were not saved from a plant', async () => {
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    expect(screen.getByRole('dialog', {name: 'Which seeds are you adding?'})).toBeInTheDocument();
  });

  it('offers barcode lookup immediately after choosing bought seeds', async () => {
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    expect(screen.getByLabelText('Got a barcode?')).toBeInTheDocument();
  });

  it('offers the barcode step before the quantity dialog for a pre-selected crop', async () => {
    render(<PlantingFlow action="seeds" plantings={[]} crop={{id: 5, name: 'Tomato'}} onClose={vi.fn()} />);
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    expect(screen.getByLabelText('Got a barcode?')).toBeInTheDocument();
  });

  it('continues directly to the quantity dialog for a pre-selected crop', async () => {
    render(<PlantingFlow action="seeds" plantings={[]} crop={{id: 5, name: 'Tomato'}} onClose={vi.fn()} />);
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    await userEvent.click(screen.getByRole('button', {name: 'Next'}));
    expect(screen.getByRole('dialog', {name: 'Seeds Tomato'})).toBeInTheDocument();
  });

  it('offers crop selection after the barcode step', async () => {
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    await userEvent.click(screen.getByRole('button', {name: 'Next'}));
    expect(screen.getByRole('button', {name: 'Choose Kale'})).toBeInTheDocument();
  });

  it('returns to barcode lookup from crop selection', async () => {
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    await userEvent.click(screen.getByRole('button', {name: 'Next'}));
    await userEvent.click(screen.getByRole('button', {name: 'Back'}));
    expect(screen.getByLabelText('Got a barcode?')).toBeInTheDocument();
  });

  it('selects the matched crop after entering a barcode', async () => {
    const fetch = vi.fn().mockResolvedValue({ok: true, json: async () => ({seed: {crop: {id: 5, name: 'Tomato'}, variety: 'Roma'}})});
    vi.stubGlobal('fetch', fetch);
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    await userEvent.type(screen.getByLabelText('Got a barcode?'), '9310428001017');
    await userEvent.click(screen.getByRole('button', {name: 'Look up barcode'}));
    expect(await screen.findByRole('textbox', {name: 'Which crop?'})).toHaveValue('Tomato');
    vi.unstubAllGlobals();
  });

  it('looks up a barcode when Enter is pressed in the barcode field', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ok: true, json: async () => ({seed: {crop: {id: 5, name: 'Tomato'}}})}));
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    await userEvent.type(screen.getByLabelText('Got a barcode?'), '9310428001017{Enter}');
    expect(await screen.findByRole('textbox', {name: 'Which crop?'})).toHaveValue('Tomato');
    vi.unstubAllGlobals();
  });

  it('trims surrounding whitespace before looking up a barcode', async () => {
    const fetch = vi.fn().mockResolvedValue({ok: true, json: async () => ({seed: {}})});
    vi.stubGlobal('fetch', fetch);
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    await userEvent.type(screen.getByLabelText('Got a barcode?'), '123456789012 ');
    await userEvent.click(screen.getByRole('button', {name: 'Look up barcode'}));
    expect(fetch).toHaveBeenCalledWith('/seeds/barcode_match.json?barcode=123456789012', expect.anything());
    vi.unstubAllGlobals();
  });

  it('does not carry matched packet facts into a different source', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ok: true, json: async () => ({seed: {crop: {id: 5, name: 'Tomato'}, sow_months: [3, 4]}})}));
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    await userEvent.type(screen.getByLabelText('Got a barcode?'), '9310428001017');
    await userEvent.click(screen.getByRole('button', {name: 'Look up barcode'}));
    await screen.findByRole('textbox', {name: 'Which crop?'});
    await userEvent.click(screen.getByRole('button', {name: 'Back'}));
    await userEvent.click(screen.getByRole('button', {name: 'Back'}));
    await userEvent.click(screen.getByRole('button', {name: 'Ordered from a seed catalogue'}));
    await userEvent.click(screen.getByRole('button', {name: 'Choose Kale'}));
    expect(screen.getByRole('dialog', {name: 'Seeds Kale'})).not.toHaveAttribute('data-sow-months');
    vi.unstubAllGlobals();
  });

  it('ignores a barcode lookup response after a newer lookup completes', async () => {
    const replies = {};
    vi.stubGlobal('fetch', vi.fn((url) => new Promise((resolve) => { replies[new URL(url, 'http://localhost').searchParams.get('barcode')] = resolve; })));
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    const input = screen.getByLabelText('Got a barcode?');
    await userEvent.type(input, '123456789012');
    await userEvent.click(screen.getByRole('button', {name: 'Look up barcode'}));
    await userEvent.clear(input);
    await userEvent.type(input, '9310428001017');
    await userEvent.click(screen.getByRole('button', {name: 'Look up barcode'}));
    replies['9310428001017']({ok: true, json: async () => ({seed: {crop: {id: 5, name: 'Tomato'}}})});
    await screen.findByRole('textbox', {name: 'Which crop?'});
    await act(async () => { replies['123456789012']({ok: true, json: async () => ({seed: {crop: {id: 9, name: 'Kale'}}})}); });
    expect(screen.getByRole('textbox', {name: 'Which crop?'})).toHaveValue('Tomato');
    vi.unstubAllGlobals();
  });

  it('continues with the matched crop and barcode', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ok: true, json: async () => ({seed: {crop: {id: 5, name: 'Tomato'}, variety: 'Roma'}})}));
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    await userEvent.type(screen.getByLabelText('Got a barcode?'), '9310428001017');
    await userEvent.click(screen.getByRole('button', {name: 'Look up barcode'}));
    await userEvent.click(await screen.findByRole('button', {name: 'Next'}));
    expect(screen.getByRole('dialog', {name: 'Seeds Tomato'})).toHaveAttribute('data-barcode', '9310428001017');
    vi.unstubAllGlobals();
  });

  it('shows an information alert on the crop step when a barcode has no match', async () => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ok: true, json: async () => ({seed: {}})}));
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I bought'}));
    await userEvent.type(screen.getByLabelText('Got a barcode?'), '9310428001017');
    await userEvent.click(screen.getByRole('button', {name: 'Look up barcode'}));
    expect(await screen.findByRole('status')).toHaveClass('alert-info');
    vi.unstubAllGlobals();
  });

  it.each(['Ordered from a seed catalogue', 'From a seed bank or library', 'Traded with someone', 'Somewhere else, or not sure'])('offers %s as a source of seeds', async (name) => {
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name}));
    expect(screen.getByRole('dialog', {name: 'Which seeds are you adding?'})).toBeInTheDocument();
  });

  it('does not offer something else when saving seeds from a plant', async () => {
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I saved from my plants'}));
    expect(screen.queryByRole('button', {name: 'Something else'})).not.toBeInTheDocument();
  });

  it('uses small tiles for more than twelve plantings', async () => {
    const many = Array.from({length: 13}, (_, index) => ({id: index, crop: {name: `Crop ${index}`}}));
    await open('harvest', many);
    expect(screen.getByRole('group', {name: 'Your plantings'})).toHaveClass('planting-tiles-small');
  });

  it('badges what is ready', async () => {
    await open('harvest');
    expect(screen.getByText('ready')).toBeInTheDocument();
  });

  it('opens the harvest dialog for the chosen planting', async () => {
    await open('harvest');
    await userEvent.click(screen.getByRole('button', {name: /^Kale/}));
    expect(screen.getByRole('dialog', {name: 'Harvest Kale'})).toBeInTheDocument();
  });

  it('opens the seeds dialog for the chosen planting', async () => {
    await open('seeds');
    await userEvent.click(screen.getByRole('button', {name: 'Seeds I saved from my plants'}));
    await userEvent.click(screen.getByRole('button', {name: /Tomato/}));
    expect(screen.getByRole('dialog', {name: 'Seeds Tomato'})).toBeInTheDocument();
  });

  it('cancels', async () => {
    await open('harvest');
    await userEvent.click(screen.getByRole('button', {name: 'Cancel'}));
    expect(screen.queryByRole('dialog')).not.toBeInTheDocument();
  });

  describe('when the crop searched for has plantings', () => {
    const growing = [
      {id: 1, crop: {id: 9, name: 'Kale', ancestor_ids: [9]}},
      {id: 2, crop: {id: 20, name: 'Red Russian kale', ancestor_ids: [20, 9]}},
      {id: 3, crop: {id: 5, name: 'Tomato', ancestor_ids: [5]}},
    ];

    beforeEach(async () => {
      await open('harvest', growing);
      await userEvent.click(screen.getByRole('button', {name: 'Choose Kale'}));
    });

    it('asks which of the plantings', () => {
      expect(screen.getByRole('dialog', {name: 'Which Kale did you harvest?'})).toBeInTheDocument();
    });

    it('lists the plantings of the crop and of its varieties', () => {
      expect(screen.getAllByRole('button', {name: /^(Kale|Red Russian kale)/})).toHaveLength(2);
    });

    it('leaves out plantings of other crops', () => {
      expect(screen.queryByRole('button', {name: /^Tomato/})).not.toBeInTheDocument();
    });

    it('opens the harvest dialog for the chosen planting', async () => {
      await userEvent.click(screen.getByRole('button', {name: /^Red Russian kale/}));
      expect(screen.getByRole('dialog', {name: 'Harvest Red Russian kale'})).toBeInTheDocument();
    });

    it('harvests the crop itself when none of them is right', async () => {
      await userEvent.click(screen.getByRole('button', {name: 'None of these'}));
      expect(screen.getByRole('dialog', {name: 'Harvest Kale'})).toBeInTheDocument();
    });

    it('changes to another crop without going back', async () => {
      await userEvent.click(screen.getByRole('button', {name: 'Choose Tomato'}));
      expect(screen.getByRole('dialog', {name: 'Which Tomato did you harvest?'})).toBeInTheDocument();
    });

    it('goes back to the first step', async () => {
      await userEvent.click(screen.getByRole('button', {name: 'Back'}));
      expect(screen.getByRole('dialog', {name: 'What did you harvest?'})).toBeInTheDocument();
    });
  });

  describe('with nothing growing', () => {
    it('says to plant something first', async () => {
      await open('harvest', []);
      expect(screen.getByText(/nothing growing yet/)).toBeInTheDocument();
    });
  });
});
