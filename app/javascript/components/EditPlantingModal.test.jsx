import {render, screen} from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import {describe, expect, it, vi} from 'vitest';

import EditPlantingModal from './EditPlantingModal';

vi.mock('./CropPicker', () => ({
  default: ({onChoose}) => <button type="button" onClick={() => onChoose({id: 8, name: 'Kale'})}>Pick kale</button>,
}));

const planting = {id: 1, url: '/plantings/tomato', crop: {name: 'Tomato'}};
const form = {
  planting: {
    crop: {id: 5, name: 'Tomato'}, planted_at: '2025-05-01', planted_from: 'seed', sunniness: 'sun', quantity: 3,
    variety: 'Brandywine', overall_rating: 4, description: 'Doing well', finished: false, finished_at: '', failed: false,
  },
  labels: {variety: 'Variety'},
  planted_from_values: ['seed', 'seedling'],
  sunniness_values: ['sun', 'shade'],
  origin: {
    initial_value: {planted_from: 'seed', parent_seed_id: 7, seedling_attributes: {}},
    kinds: [{value: 'seed', label: 'Seed'}, {value: 'seedling', label: 'Seedling'}, {value: 'cutting', label: 'Cutting'}],
    seeds: [{id: 7, name: 'Tomato packet'}, {id: 8, name: 'Other tomato packet'}],
    seedling_sources: [{value: 'nursery', label: 'Nursery'}],
    labels: {grown_from: 'Grown from', method: 'Starting method', packet: 'Seed packet', no_packet: 'No linked packet',
      not_recorded: 'Not recorded', source: 'Seedling source', supplier: 'Supplier', label_text: 'Label text'},
  },
};

function stubFetch(...replies) {
  const fetch = vi.fn();
  replies.forEach((reply) => fetch.mockResolvedValueOnce({ok: reply.ok ?? true, status: reply.status ?? 200, json: async () => reply.data ?? {}}));
  vi.stubGlobal('fetch', fetch);
  return fetch;
}

function setup() {
  const onSaved = vi.fn();
  render(<EditPlantingModal planting={planting} onClose={vi.fn()} onSaved={onSaved} />);
  return onSaved;
}

describe('EditPlantingModal', () => {
  it('is titled for the crop', () => {
    stubFetch({data: form});
    setup();
    expect(screen.getByRole('dialog', {name: 'Edit Tomato'})).toBeInTheDocument();
  });

  it('shows it is loading', () => {
    stubFetch({data: form});
    setup();
    expect(screen.getByRole('status')).toHaveTextContent('Loading…');
  });

  it('loads the planting\'s edit form', async () => {
    const fetch = stubFetch({data: form});
    setup();
    await screen.findByLabelText('When?');
    expect(fetch).toHaveBeenCalledWith('/plantings/tomato/edit.json', expect.anything());
  });

  it('fills in the current values', async () => {
    stubFetch({data: form});
    setup();
    expect(await screen.findByLabelText('Tell us more about it')).toHaveValue('Doing well');
  });

  it('shows the rating', async () => {
    stubFetch({data: form});
    setup();
    expect(await screen.findByRole('radio', {name: '4 of 5'})).toBeChecked();
  });

  it('fills in the variety', async () => {
    stubFetch({data: form});
    setup();
    expect(await screen.findByLabelText(form.labels.variety)).toHaveValue('Brandywine');
  });

  it('saves a changed variety', async () => {
    const fetch = stubFetch({data: form}, {data: {garden: {}}});
    setup();
    const variety = await screen.findByLabelText(form.labels.variety);
    await userEvent.clear(variety);
    await userEvent.type(variety, 'Roma');
    await userEvent.click(screen.getByRole('button', {name: 'Save'}));
    expect(JSON.parse(fetch.mock.calls[1][1].body).planting.variety).toBe('Roma');
  });

  it('has no finished date until finished is ticked', async () => {
    stubFetch({data: form});
    setup();
    await screen.findByLabelText('When?');
    expect(screen.queryByLabelText('Finished date')).not.toBeInTheDocument();
  });

  it('asks for a finished date once finished is ticked', async () => {
    stubFetch({data: form});
    setup();
    await userEvent.click(await screen.findByLabelText('Mark as finished'));
    expect(screen.getByLabelText('Finished date')).toBeInTheDocument();
  });

  it('clears the finished date when finished is unticked', async () => {
    const fetch = stubFetch({data: {...form, planting: {...form.planting, finished: true, finished_at: '2025-06-01'}}}, {data: {garden: {}}});
    setup();
    await userEvent.click(await screen.findByLabelText('Mark as finished'));
    await userEvent.click(screen.getByRole('button', {name: 'Save'}));
    expect(JSON.parse(fetch.mock.calls[1][1].body).planting.finished_at).toBe('');
  });

  it('changes the crop', async () => {
    const fetch = stubFetch({data: form}, {data: {garden: {}}});
    setup();
    await userEvent.click(await screen.findByRole('button', {name: /Change/}));
    await userEvent.click(screen.getByRole('button', {name: 'Pick kale'}));
    await userEvent.click(screen.getByRole('button', {name: 'Save'}));
    expect(JSON.parse(fetch.mock.calls[1][1].body).planting.crop_id).toBe(8);
  });

  it('patches the planting', async () => {
    const fetch = stubFetch({data: form}, {data: {garden: {}}});
    setup();
    await userEvent.click(await screen.findByRole('button', {name: 'Save'}));
    expect(fetch).toHaveBeenLastCalledWith('/plantings/tomato', expect.objectContaining({method: 'PATCH'}));
  });

  it('fills in the linked seed packet', async () => {
    stubFetch({data: form});
    setup();
    expect(await screen.findByLabelText(form.origin.labels.packet)).toHaveValue('7');
  });

  it('saves a changed seed packet with the other edits', async () => {
    const fetch = stubFetch({data: form}, {data: {garden: {}}});
    setup();
    await userEvent.selectOptions(await screen.findByLabelText(form.origin.labels.packet), '8');
    await userEvent.click(screen.getByRole('button', {name: 'Save'}));
    expect(JSON.parse(fetch.mock.calls[1][1].body).planting.parent_seed_id).toBe('8');
  });

  it('removes a linked packet when changing the starting method', async () => {
    const fetch = stubFetch({data: form}, {data: {garden: {}}});
    setup();
    await userEvent.selectOptions(await screen.findByLabelText(form.origin.labels.method), 'cutting');
    await userEvent.click(screen.getByRole('button', {name: 'Save'}));
    expect(JSON.parse(fetch.mock.calls[1][1].body).planting).toMatchObject({planted_from: 'cutting', parent_seed_id: null});
  });

  it('saves seedling details', async () => {
    const fetch = stubFetch({data: form}, {data: {garden: {}}});
    setup();
    await userEvent.selectOptions(await screen.findByLabelText(form.origin.labels.method), 'seedling');
    await userEvent.selectOptions(screen.getByLabelText(form.origin.labels.source), 'nursery');
    await userEvent.type(screen.getByLabelText(form.origin.labels.supplier), 'Local nursery');
    await userEvent.click(screen.getByRole('button', {name: 'Save'}));
    expect(JSON.parse(fetch.mock.calls[1][1].body).planting.seedling_attributes).toEqual({source: 'nursery', supplier: 'Local nursery'});
  });

  it('fills in existing seedling details', async () => {
    stubFetch({data: {...form, origin: {...form.origin, initial_value: {
      planted_from: 'seedling', parent_seed_id: null, seedling_attributes: {source: 'nursery', supplier: 'Local nursery'},
    }}}});
    setup();
    expect(await screen.findByLabelText(form.origin.labels.supplier)).toHaveValue('Local nursery');
  });

  it('does not save an origin change before submitting the form', async () => {
    const fetch = stubFetch({data: form});
    setup();
    await userEvent.selectOptions(await screen.findByLabelText(form.origin.labels.packet), '8');
    expect(fetch).toHaveBeenCalledTimes(1);
  });

  it('hands the refreshed garden to onSaved', async () => {
    stubFetch({data: form}, {data: {garden: {id: 4}}});
    const onSaved = setup();
    await userEvent.click(await screen.findByRole('button', {name: 'Save'}));
    expect(onSaved).toHaveBeenCalledWith({id: 4});
  });

  it('lists the server\'s reasons', async () => {
    stubFetch({data: form}, {ok: false, status: 422, data: {errors: {quantity: ['must be positive']}}});
    setup();
    await userEvent.click(await screen.findByRole('button', {name: 'Save'}));
    expect(await screen.findByText('Quantity must be positive')).toBeInTheDocument();
  });

  it('says when it could not be loaded', async () => {
    stubFetch({ok: false, status: 500});
    setup();
    expect(await screen.findByRole('alert')).toHaveTextContent('Couldn’t load this planting');
  });
});
