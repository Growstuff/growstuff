import {afterEach, beforeEach, describe, expect, it, vi} from 'vitest';

const CELEBRATIONS = {
  levels: {
    one: {lead: 'Nice one!', note: 'The snail is impressed.'},
    two: {lead: 'Two in a row!', note: 'The snail is quick.'},
    three: {lead: 'Hat-trick!', note: 'The snail stopped.'},
    many: {lead: 'On a roll!', note: 'The snails are called.'},
  },
  slow: 'Slow and steady.',
  crossed_off: 'Crossed off "%{name}"',
  undo: 'Undo',
  done: {one: '1 job done this week.', other: '%{count} jobs done this week.'},
};

const row = (id, name, extra = '') => `
  <div class="notepad-job" draggable="true" data-url="/jobs/${name.toLowerCase()}" data-id="${id}">
    <form class="notepad-tick" action="/jobs/${name.toLowerCase()}" method="post">
      <input type="hidden" name="_method" value="patch">
      <input type="hidden" name="job[finished]" value="1">
      <button type="submit" class="notepad-box"></button>
    </form>
    <span class="notepad-name" data-edit-label="Job name">${name}</span>
    <span class="notepad-edit-hint" hidden>Enter to save, Esc to cancel</span>
    ${extra}
    <div class="notepad-menu"><a href="/jobs/${name.toLowerCase()}/edit" data-notepad-edit="true">Edit</a></div>
  </div>`;

const page = () => `
  <meta name="csrf-token" content="token-123">
  <div class="notepad">
    <form class="notepad-add" action="/jobs" method="post"
          data-kinds='{"planting":"Planting","seed":"Seeds","crop":"Crop","garden":"Garden","domesticatedanimal":"Animal"}' data-suggestions-url="/jobs/suggestions">
      <input type="text" name="job[name]">
      <input type="submit" value="Add" data-saving-label="Adding…">
      <input type="hidden" id="notepad-garden-id" name="job[garden_id]">
      <input type="hidden" id="notepad-jobbable-type" name="job[jobbable_type]">
      <input type="hidden" id="notepad-jobbable-id" name="job[jobbable_id]">
      <ul id="notepad-suggestions" hidden></ul>
    </form>
    <div id="notepad-link" data-remove-label="Remove link" hidden><span class="notepad-link-text"></span><button type="button">x</button></div>
    <p id="notepad-add-saving" hidden data-template="Adding “%{name}”…">
      <span class="notepad-spinner"></span><span class="notepad-add-saving-text"></span>
    </p>
    <p id="notepad-add-failed" hidden>That job may not have been added.</p>
    <button id="notepad-hide-done" type="button" data-url="/members/alice/jobs" hidden>Hide done</button>
    <div id="notepad-groups" data-celebrations='${JSON.stringify(CELEBRATIONS)}'>
      <div class="notepad-group" data-drop="2026-10-23"><h2>Today</h2>${row(1, 'Water')}</div>
      <div class="notepad-group" data-drop="none"><h2>Some day</h2><p class="notepad-drop-hint">Drag a job here.</p></div>
      <div class="notepad-group"><h2>Overdue</h2>${row(2, 'Weed')}</div>
    </div>
    <span id="notepad-snail-caption">Slow and steady.</span>
  </div>`;

const answer = (html = '<div class="notepad-group" data-drop="2026-10-23"><h2>Today</h2></div>', done = '0') => ({
  ok: true,
  headers: {get: () => done},
  text: () => Promise.resolve(html),
});

const flush = () => new Promise((resolve) => setTimeout(resolve, 0));

// The script wires itself up when the page has loaded. Import it fresh for each
// test and run that step by hand, so earlier tests' wiring doesn't pile up.
const start = async () => {
  vi.resetModules();
  const listen = vi.spyOn(document, 'addEventListener').mockImplementation(() => {});
  await import('./job_notepad');
  const handlers = listen.mock.calls.filter(([name]) => name === 'DOMContentLoaded').map(([, handler]) => handler);
  listen.mockRestore();
  handlers.forEach((handler) => handler());
};

const submit = (form) => form.dispatchEvent(new Event('submit', {bubbles: true, cancelable: true}));

const dragEvent = (type) => {
  const event = new Event(type, {bubbles: true, cancelable: true});
  event.dataTransfer = {setData: vi.fn(), effectAllowed: ''};
  return event;
};

let fetchMock;

describe('ordering jobs within a day', () => {
  const prepare = async (clientY) => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    const group = document.querySelector('.notepad-group');
    group.insertAdjacentHTML('beforeend', row(3, 'Sow'));
    const rows = group.querySelectorAll('.notepad-job');
    rows.forEach((el) => { el.dataset.dueDate = '2026-10-23'; });
    rows[0].getBoundingClientRect = () => ({top: 0, height: 50});
    rows[1].getBoundingClientRect = () => ({top: 50, height: 50});
    await start();
    rows[1].dispatchEvent(dragEvent('dragstart'));
    const drop = dragEvent('drop');
    drop.clientY = clientY;
    group.dispatchEvent(drop);
    await flush();
    return group;
  };

  it('sends the row to insert before', async () => {
    await prepare(10);
    expect(fetchMock.mock.calls[0][1].body.get('before_id')).toBe('1');
  });

  it('shows the chosen order while saving', async () => {
    const group = await prepare(10);
    expect(Array.from(group.querySelectorAll('.notepad-job')).map((el) => el.dataset.id)).toEqual(['3', '1']);
  });

  it('sends an empty target when dropping after the last row', async () => {
    await prepare(100);
    expect(fetchMock.mock.calls[0][1].body.get('before_id')).toBe('');
  });

  it('uses the target row’s day in a group spanning several days', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    const group = document.querySelector('.notepad-group');
    const target = group.querySelector('.notepad-job');
    target.dataset.dueDate = '2026-10-24';
    target.getBoundingClientRect = () => ({top: 50, height: 50});
    await start();
    document.querySelector('[data-id="2"]').dispatchEvent(dragEvent('dragstart'));
    const drop = dragEvent('drop');
    drop.clientY = 40;
    target.dispatchEvent(drop);
    await flush();
    expect(fetchMock.mock.calls[0][1].body.get('job[due_date]')).toBe('2026-10-24');
  });
});

beforeEach(() => {
  document.body.innerHTML = page();
  fetchMock = vi.fn();
  vi.stubGlobal('fetch', fetchMock);
});

afterEach(() => {
  document.body.innerHTML = '';
});

describe('a notepad on a garden\'s page', () => {
  it('says which garden every request is for', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    document.getElementById('notepad-groups').dataset.gardenId = '7';
    await start();
    document.querySelector('.notepad-add input[type="text"]').value = 'Net the berries';
    submit(document.querySelector('.notepad-add'));
    await flush();

    expect(fetchMock.mock.calls[0][1].body.get('garden_id')).toBe('7');
  });

  it('says nothing of a garden on the jobs page', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    await start();
    document.querySelector('.notepad-add input[type="text"]').value = 'Net the berries';
    submit(document.querySelector('.notepad-add'));
    await flush();

    expect(fetchMock.mock.calls[0][1].body.has('garden_id')).toBe(false);
  });
});

describe('a notepad on an animal page', () => {
  beforeEach(() => {
    document.getElementById('notepad-groups').dataset.animalId = '9';
    document.getElementById('notepad-jobbable-type').value = 'DomesticatedAnimal';
    document.getElementById('notepad-jobbable-id').value = '9';
  });

  it('keeps mutations scoped to the animal', async () => {
    fetchMock.mockResolvedValue(answer());
    await start();
    submit(document.querySelector('.notepad-tick'));
    await flush();
    expect(fetchMock.mock.calls[0][1].body.get('animal_id')).toBe('9');
  });

  it('retains the animal link for the next quick-added job', async () => {
    fetchMock.mockResolvedValue(answer());
    await start();
    const form = document.querySelector('.notepad-add');
    form.querySelector('input[type="text"]').value = 'Feed Clover';
    submit(form);
    await flush();
    form.querySelector('input[type="text"]').value = 'Check water';
    submit(form);
    await flush();
    expect(fetchMock.mock.calls[1][1].body.get('job[jobbable_id]')).toBe('9');
  });

  it('includes the default animal in saved mentions', async () => {
    fetchMock.mockResolvedValue(answer());
    await start();
    const form = document.querySelector('.notepad-add');
    form.querySelector('input[type="text"]').value = 'Feed Clover';
    submit(form);
    await flush();
    expect(Array.from(fetchMock.mock.calls[0][1].body.entries()).filter(([key]) => key.includes('[mentions]'))).toEqual([
      ['job[mentions][0][type]', 'DomesticatedAnimal'], ['job[mentions][0][id]', '9'],
    ]);
  });

  it('keeps the animal scope when hiding completed jobs', async () => {
    fetchMock.mockResolvedValue(answer());
    await start();
    document.getElementById('notepad-hide-done').click();
    await flush();
    expect(fetchMock.mock.calls[0][0]).toContain('animal_id=9');
  });
});

describe('adding a job', () => {
  const type = (text) => {
    document.querySelector('.notepad-add input[type="text"]').value = text;
  };

  it('shows that the job is on its way', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    await start();
    type('Sow the peas');
    submit(document.querySelector('.notepad-add'));

    expect(document.getElementById('notepad-add-saving').hidden).toBe(false);
    expect(document.querySelector('.notepad-add-saving-text').textContent).toBe('Adding “Sow the peas”…');
  });

  it('holds the button, saying Adding, while it is sent', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    await start();
    type('Sow the peas');
    submit(document.querySelector('.notepad-add'));

    const button = document.querySelector('.notepad-add input[type="submit"]');
    expect([button.disabled, button.value]).toEqual([true, 'Adding…']);
  });

  it('does not send a second time while the first is on its way', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    await start();
    type('Sow the peas');
    submit(document.querySelector('.notepad-add'));
    submit(document.querySelector('.notepad-add'));
    await flush();

    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it('sends the job with the page token, as an AJAX request', async () => {
    fetchMock.mockResolvedValue(answer());
    await start();
    type('Sow the peas');
    submit(document.querySelector('.notepad-add'));
    await flush();

    const [url, options] = fetchMock.mock.calls[0];
    expect([url, options.headers['X-CSRF-Token'], options.headers['X-Requested-With']]).toEqual(['http://localhost:3000/jobs', 'token-123', 'XMLHttpRequest']);
    expect(options.body.get('job[name]')).toBe('Sow the peas');
  });

  it('clears the box and the saving line once it has landed', async () => {
    fetchMock.mockResolvedValue(answer('<div class="notepad-group"><h2>Today</h2></div>'));
    await start();
    type('Sow the peas');
    submit(document.querySelector('.notepad-add'));
    await flush();

    expect(document.querySelector('.notepad-add input[type="text"]').value).toBe('');
    expect(document.getElementById('notepad-add-saving').hidden).toBe(true);
    expect(document.querySelector('.notepad-add input[type="submit"]').disabled).toBe(false);
  });

  it('shows the groups the server sends back', async () => {
    fetchMock.mockResolvedValue(answer('<div class="notepad-group" id="fresh"><h2>Today</h2></div>'));
    await start();
    type('Sow the peas');
    submit(document.querySelector('.notepad-add'));
    await flush();

    expect(document.querySelector('#notepad-groups #fresh')).not.toBeNull();
  });

  it('leaves what was typed while it was on its way', async () => {
    let finish;
    fetchMock.mockReturnValue(new Promise((resolve) => { finish = resolve; }));
    await start();
    type('Sow the peas');
    submit(document.querySelector('.notepad-add'));
    type('Water the beds');
    finish(answer());
    await flush();

    expect(document.querySelector('.notepad-add input[type="text"]').value).toBe('Water the beds');
  });

  it('ignores an empty box', async () => {
    await start();
    type('   ');
    submit(document.querySelector('.notepad-add'));

    expect(fetchMock).not.toHaveBeenCalled();
  });

describe('hiding done jobs', () => {
  const hideDone = () => document.getElementById('notepad-hide-done');

  it('sends an AJAX GET request with Accept: text/html and updates groups', async () => {
    fetchMock.mockResolvedValue(answer('<div class="notepad-group" id="cleared"><h2>Done</h2></div>'));
    await start();
    hideDone().hidden = false;
    hideDone().dispatchEvent(new MouseEvent('click', {bubbles: true, cancelable: true}));
    await flush();

    const [url, options] = fetchMock.mock.calls[0];
    expect(url).toBe('http://localhost:3000/members/alice/jobs');
    expect(options.method).toBe('GET');
    expect(options.headers['Accept']).toBe('text/html');
    expect(options.headers['X-Requested-With']).toBe('XMLHttpRequest');
    expect(document.querySelector('#notepad-groups #cleared')).not.toBeNull();
  });

  it('includes garden_id if present on notepad groups', async () => {
    fetchMock.mockResolvedValue(answer());
    document.getElementById('notepad-groups').dataset.gardenId = '7';
    await start();
    hideDone().dispatchEvent(new MouseEvent('click', {bubbles: true, cancelable: true}));
    await flush();

    const [url] = fetchMock.mock.calls[0];
    expect(url).toBe('http://localhost:3000/members/alice/jobs?garden_id=7');
  });
});

  describe('when it fails', () => {
    beforeEach(async () => {
      fetchMock.mockResolvedValue({ok: false, status: 500, headers: {get: () => null}, text: () => Promise.resolve('')});
      await start();
      type('Sow the peas');
      submit(document.querySelector('.notepad-add'));
      await flush();
    });

    it('says the job may not have been added', () => {
      expect(document.getElementById('notepad-add-failed').hidden).toBe(false);
    });

    it('keeps the job in the box', () => {
      expect(document.querySelector('.notepad-add input[type="text"]').value).toBe('Sow the peas');
    });

    it('lets it be tried again, and stops saying it is on its way', () => {
      expect(document.querySelector('.notepad-add input[type="submit"]').disabled).toBe(false);
      expect(document.getElementById('notepad-add-saving').hidden).toBe(true);
    });

    it('does not send it again by itself', () => {
      expect(fetchMock).toHaveBeenCalledTimes(1);
    });
  });
});

describe('dropping a job on a day', () => {
  const drop = (from, to) => {
    from.dispatchEvent(dragEvent('dragstart'));
    to.dispatchEvent(dragEvent('drop'));
  };
  const groupFor = (day) => document.querySelector(`.notepad-group[data-drop="${day}"]`);

  it('shows the job in its new place at once, marked as saving', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    await start();
    const water = document.querySelector('.notepad-job[data-id="2"]');
    drop(water, groupFor('none'));

    expect(water.parentElement).toBe(groupFor('none'));
    expect(water.classList.contains('saving')).toBe(true);
  });

  it('takes away the hint for an empty group', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    await start();
    drop(document.querySelector('.notepad-job[data-id="2"]'), groupFor('none'));

    expect(groupFor('none').querySelector('.notepad-drop-hint')).toBeNull();
  });

  it('asks for the group\'s day', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    await start();
    drop(document.querySelector('.notepad-job[data-id="2"]'), groupFor('2026-10-23'));
    await flush();

    const [url, options] = fetchMock.mock.calls[0];
    expect([url, options.body.get('_method'), options.body.get('job[due_date]')]).toEqual(['/jobs/weed', 'patch', '2026-10-23']);
  });

  it('asks for no day when dropped on Some day', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    await start();
    drop(document.querySelector('.notepad-job[data-id="1"]'), groupFor('none'));
    await flush();

    expect(fetchMock.mock.calls[0][1].body.get('job[due_date]')).toBe('');
  });

  it('shows the groups the server sends back', async () => {
    fetchMock.mockResolvedValue(answer('<div class="notepad-group" id="fresh"></div>'));
    await start();
    drop(document.querySelector('.notepad-job[data-id="2"]'), groupFor('none'));
    await flush();

    expect(document.querySelector('#notepad-groups #fresh')).not.toBeNull();
    expect(document.querySelector('.saving')).toBeNull();
  });

  it('does nothing when dropped where jobs cannot go', async () => {
    await start();
    const water = document.querySelector('.notepad-job[data-id="1"]');
    drop(water, document.querySelector('.notepad-group:not([data-drop])'));

    expect(fetchMock).not.toHaveBeenCalled();
    expect(water.classList.contains('saving')).toBe(false);
  });
});

describe('crossing a job off', () => {
  const tick = (id) => document.querySelector(`.notepad-job[data-id="${id}"] .notepad-tick`);
  const keepers = (call) => fetchMock.mock.calls[call][1].body.getAll('keep[]');

  it('marks the row as saving until the server answers', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    await start();
    submit(tick(1));

    expect(document.querySelector('.notepad-job[data-id="1"]').classList.contains('saving')).toBe(true);
  });

  it('tells the server to leave the job where it is', async () => {
    fetchMock.mockResolvedValue(answer());
    await start();
    submit(tick(1));
    await flush();

    expect(keepers(0)).toEqual(['1']);
  });

  it('goes on saying so in later requests, until the page is loaded again', async () => {
    fetchMock.mockImplementation(() => Promise.resolve(answer(`<div class="notepad-group">${row(1, 'Water')}${row(2, 'Weed')}</div>`)));
    await start();
    submit(tick(1));
    await flush();
    document.querySelector('.notepad-add input[type="text"]').value = 'Another';
    submit(document.querySelector('.notepad-add'));
    await flush();

    expect(keepers(1)).toEqual(['1']);
  });

  it('stops saying so for a job that is put back', async () => {
    fetchMock.mockImplementation(() => Promise.resolve(answer(`<div class="notepad-group">${row(1, 'Water')}</div>`)));
    await start();
    submit(tick(1));
    await flush();
    tick(1).querySelector('input[name="job[finished]"]').value = '0';
    submit(tick(1));
    await flush();

    expect(keepers(1)).toEqual([]);
  });

  it('sends changes one at a time, in the order they were made', async () => {
    let finishFirst;
    fetchMock
      .mockReturnValueOnce(new Promise((resolve) => { finishFirst = resolve; }))
      .mockResolvedValue(answer());
    await start();
    submit(tick(1));
    submit(tick(2));
    await flush();

    expect(fetchMock).toHaveBeenCalledTimes(1);

    finishFirst(answer(`<div class="notepad-group">${row(1, 'Water')}${row(2, 'Weed')}</div>`));
    await flush();

    expect(fetchMock).toHaveBeenCalledTimes(2);
    expect(fetchMock.mock.calls[0][0]).toMatch(/\/jobs\/water$/);
    expect(fetchMock.mock.calls[1][0]).toMatch(/\/jobs\/weed$/);
  });

  it('goes on with the next change when one fails', async () => {
    fetchMock
      .mockResolvedValueOnce({ok: false, status: 500, headers: {get: () => null}, text: () => Promise.resolve('')})
      .mockResolvedValue(answer());
    await start();
    submit(tick(1));
    submit(tick(2));
    await flush();
    await flush();

    expect(fetchMock).toHaveBeenCalledTimes(2);
  });

  it('puts focus back on the tick box once the list is drawn again', async () => {
    fetchMock.mockResolvedValue(answer(`<div class="notepad-group">${row(1, 'Water')}${row(2, 'Weed')}</div>`));
    await start();
    tick(1).querySelector('button').focus();
    submit(tick(1));
    await flush();

    expect(document.activeElement).toBe(tick(1).querySelector('button'));
  });

  it('does not take focus back from elsewhere', async () => {
    fetchMock.mockResolvedValue(answer(`<div class="notepad-group">${row(1, 'Water')}</div>`));
    await start();
    tick(1).querySelector('button').focus();
    submit(tick(1));
    document.querySelector('.notepad-add input[type="text"]').focus();
    await flush();

    expect(document.activeElement).toBe(document.querySelector('.notepad-add input[type="text"]'));
  });

  it('shows how many jobs are done this week', async () => {
    fetchMock.mockResolvedValue(answer(`<div class="notepad-group">${row(1, 'Water')}</div>`, '3'));
    await start();
    submit(tick(1));
    await flush();

    expect(document.getElementById('notepad-snail-caption').textContent).toBe('Slow and steady. 3 jobs done this week.');
  });
});

describe('editing a job in place', () => {
  const water = () => document.querySelector('.notepad-job[data-id="1"]');
  const open = () => water().querySelector('[data-notepad-edit]').dispatchEvent(new MouseEvent('click', {bubbles: true, cancelable: true}));
  const box = () => water().querySelector('.notepad-name-input');
  const key = (name) => box().dispatchEvent(new KeyboardEvent('keydown', {key: name, bubbles: true, cancelable: true}));

  it('turns the row into an editor, with the name in a box', async () => {
    await start();
    open();

    expect(water().classList.contains('editing')).toBe(true);
    expect(box().value).toBe('Water');
    expect(box().getAttribute('aria-label')).toBe('Job name');
  });

  it('shows the hint and hides the plain name', async () => {
    await start();
    open();

    expect(water().querySelector('.notepad-edit-hint').hidden).toBe(false);
    expect(water().querySelector('.notepad-name').hidden).toBe(true);
  });

  it('does not follow the link to the form', async () => {
    await start();
    const click = new MouseEvent('click', {bubbles: true, cancelable: true});
    water().querySelector('[data-notepad-edit]').dispatchEvent(click);

    expect(click.defaultPrevented).toBe(true);
  });

  it('puts the row back on Escape, saving nothing', async () => {
    await start();
    open();
    box().value = 'Something else';
    key('Escape');

    expect(box()).toBeNull();
    expect(water().classList.contains('editing')).toBe(false);
    expect(water().querySelector('.notepad-name').textContent).toBe('Water');
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it('saves the new name on Enter', async () => {
    fetchMock.mockResolvedValue(answer());
    await start();
    open();
    box().value = 'Water the beans';
    key('Enter');
    await flush();

    const [url, options] = fetchMock.mock.calls[0];
    expect([url, options.body.get('_method'), options.body.get('job[name]')]).toEqual(['/jobs/water', 'patch', 'Water the beans']);
  });

  it('marks the row as saving while it is sent', async () => {
    fetchMock.mockReturnValue(new Promise(() => {}));
    await start();
    open();
    box().value = 'Water the beans';
    key('Enter');

    expect(water().classList.contains('saving')).toBe(true);
    expect(box().readOnly).toBe(true);
  });

  it('saves when you click away', async () => {
    fetchMock.mockResolvedValue(answer());
    await start();
    open();
    box().value = 'Water the beans';
    box().dispatchEvent(new Event('blur'));
    await flush();

    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it('saves nothing when the name is unchanged', async () => {
    await start();
    open();
    key('Enter');

    expect(fetchMock).not.toHaveBeenCalled();
    expect(box()).toBeNull();
  });

  it('saves nothing when the name is emptied', async () => {
    await start();
    open();
    box().value = '   ';
    key('Enter');

    expect(fetchMock).not.toHaveBeenCalled();
    expect(water().classList.contains('editing')).toBe(false);
  });

  it('keeps the box, with what was typed, when saving fails', async () => {
    fetchMock.mockResolvedValue({ok: false, status: 500, headers: {get: () => null}, text: () => Promise.resolve('')});
    await start();
    open();
    box().value = 'Water the beans';
    key('Enter');
    await flush();

    expect(box().value).toBe('Water the beans');
    expect(water().classList.contains('error')).toBe(true);
    expect(water().classList.contains('saving')).toBe(false);
  });
});

describe('@ suggestions', () => {
  const tomato = {
    jobbable_type: 'Planting', jobbable_id: 42, crop_name: 'tomato', label: 'tomato', detail: 'planted 3 Oct', icon_url: '/crops/tomato.svg',
  };
  const bed = {
    jobbable_type: 'Garden', garden_id: 10, crop_name: 'left bed', label: 'left bed', detail: 'Garden', icon_url: '/icons/gardens.svg',
  };

  // The suggestions come back for the one kind of request, and anything else is a save.
  const suggestionsThenSaves = () => {
    fetchMock.mockImplementation((url) => (
      url.includes('/jobs/suggestions') ?
        Promise.resolve({ok: true, json: () => Promise.resolve([tomato])}) :
        Promise.resolve(answer())
    ));
  };

  const type = async (box, text) => {
    box.value = text;
    box.dispatchEvent(new Event('input', {bubbles: true}));
    await vi.advanceTimersByTimeAsync(200);
  };

  const press = (box, name) => {
    const event = new KeyboardEvent('keydown', {key: name, bubbles: true, cancelable: true});
    box.dispatchEvent(event);
    return event;
  };

  beforeEach(() => {
    vi.useFakeTimers();
    suggestionsThenSaves();
  });

  describe('in the add box', () => {
    const addBox = () => document.querySelector('.notepad-add input[type="text"]');
    const options = () => document.getElementById('notepad-suggestions');

    const pickTwo = async () => {
      await type(addBox(), 'Tend @tom');
      press(addBox(), 'Enter');
      fetchMock.mockResolvedValue({ok: true, json: () => Promise.resolve([bed])});
      await type(addBox(), addBox().value + 'in @left');
      press(addBox(), 'Enter');
    };

    it('keeps multiple selected mentions', async () => {
      await start();
      await pickTwo();

      expect(document.querySelectorAll('#notepad-link .notepad-chip')).toHaveLength(2);
    });

    it('removes only the selected tag', async () => {
      await start();
      await pickTwo();
      document.querySelector('#notepad-link button').click();

      expect(Array.from(document.querySelectorAll('#notepad-link .notepad-link-text'), (el) => el.textContent)).toEqual(['Garden: left bed']);
    });

    it('sends all selected mentions', async () => {
      await start();
      await pickTwo();
      fetchMock.mockResolvedValue(answer());
      submit(document.querySelector('.notepad-add'));
      await vi.advanceTimersByTimeAsync(0);

      expect(Array.from(fetchMock.mock.calls.at(-1)[1].body.entries()).filter(([key]) => key.includes('[mentions]'))).toEqual([
        ['job[mentions][0][type]', 'Planting'], ['job[mentions][0][id]', '42'],
        ['job[mentions][1][type]', 'Garden'], ['job[mentions][1][id]', '10'],
      ]);
    });

    it('offers suggestions once @ and a crop name are typed', async () => {
      await start();
      await type(addBox(), 'prune the @tom');

      expect(options().hidden).toBe(false);
      expect(options().textContent).toContain('tomato');
    });

    it('asks for nothing for a bare @', async () => {
      await start();
      await type(addBox(), 'prune the @');

      expect(fetchMock).not.toHaveBeenCalled();
    });

    describe('with an animal suggestion', () => {
      beforeEach(async () => {
        fetchMock.mockResolvedValue({ok: true, json: async () => [
          {jobbable_type: 'DomesticatedAnimal', jobbable_id: 7, name: 'Henrietta', label: 'Henrietta', detail: 'Chicken', icon_url: null},
        ]});
        await start();
        await type(addBox(), 'Feed @Hen');
      });

      it('does not render a broken image without a photo', () => {
        expect(options().querySelector('img')).toBeNull();
      });

      it('replaces the mention with the animal name', () => {
        press(addBox(), 'Enter');
        expect(addBox().value).toBe('Feed Henrietta ');
      });

      it('links the selected animal to the job', () => {
        press(addBox(), 'Enter');
        expect(document.getElementById('notepad-jobbable-type').value).toBe('DomesticatedAnimal');
      });
    });

    it('asks for the crop name typed', async () => {
      await start();
      await type(addBox(), 'prune the @tom');

      expect(fetchMock.mock.calls[0][0]).toBe('/jobs/suggestions?q=tom');
    });

    it('asks only for plants in the garden, on a garden\'s page', async () => {
      document.getElementById('notepad-groups').dataset.gardenId = '7';
      await start();
      await type(addBox(), 'prune the @tom');

      expect(fetchMock.mock.calls[0][0]).toBe('/jobs/suggestions?q=tom&garden_id=7');
    });

    it('swaps the @ text for the crop name on Enter, and shows the link', async () => {
      await start();
      await type(addBox(), 'prune the @tom');
      const event = press(addBox(), 'Enter');

      expect(addBox().value).toBe('prune the tomato ');
      expect(event.defaultPrevented).toBe(true);
      expect(document.getElementById('notepad-jobbable-type').value).toBe('Planting');
      expect(document.getElementById('notepad-jobbable-id').value).toBe('42');
      expect(document.getElementById('notepad-link').hidden).toBe(false);
      expect(options().hidden).toBe(true);
    });

    it('closes the list on Escape', async () => {
      await start();
      await type(addBox(), 'prune the @tom');
      press(addBox(), 'Escape');

      expect(options().hidden).toBe(true);
    });

    it('swaps the @ text for the bed name on Enter, sets garden_id, and shows the link', async () => {
      fetchMock.mockImplementation((url) => (
        url.includes('/jobs/suggestions') ?
          Promise.resolve({ok: true, json: () => Promise.resolve([bed])}) :
          Promise.resolve(answer())
      ));
      await start();
      await type(addBox(), 'Revamp worm farm in @left');
      press(addBox(), 'Enter');

      expect(addBox().value).toBe('Revamp worm farm in left bed ');
      expect(document.getElementById('notepad-garden-id').value).toBe('10');
      expect(document.getElementById('notepad-jobbable-type').value).toBe('');
      expect(document.getElementById('notepad-jobbable-id').value).toBe('');
      expect(document.getElementById('notepad-link').textContent).toContain('Garden: left bed');
      expect(document.getElementById('notepad-link').hidden).toBe(false);
    });

    it('clears garden_id when the link is removed', async () => {
      fetchMock.mockImplementation((url) => (
        url.includes('/jobs/suggestions') ?
          Promise.resolve({ok: true, json: () => Promise.resolve([bed])}) :
          Promise.resolve(answer())
      ));
      await start();
      await type(addBox(), 'Revamp worm farm in @left');
      press(addBox(), 'Enter');

      document.querySelector('#notepad-link button').dispatchEvent(new MouseEvent('click', {bubbles: true}));
      expect(document.getElementById('notepad-garden-id').value).toBe('');
      expect(document.getElementById('notepad-link').hidden).toBe(true);
    });
  });

  describe('in the box a job is edited in', () => {
    const water = () => document.querySelector('.notepad-job[data-id="1"]');
    const editBox = () => water().querySelector('.notepad-name-input');
    const options = () => document.getElementById('notepad-edit-suggestions');
    const edit = async () => {
      await start();
      water().querySelector('[data-notepad-edit]').dispatchEvent(new MouseEvent('click', {bubbles: true, cancelable: true}));
    };
    const saves = () => fetchMock.mock.calls.filter(([url]) => !url.includes('/jobs/suggestions'));

    it('offers suggestions there too', async () => {
      await edit();
      await type(editBox(), 'Water the @tom');

      expect(options().hidden).toBe(false);
      expect(options().textContent).toContain('tomato');
    });

    it('asks only for plants in the garden, on a garden\'s page', async () => {
      document.getElementById('notepad-groups').dataset.gardenId = '7';
      await edit();
      await type(editBox(), 'Water the @tom');

      expect(fetchMock.mock.calls[0][0]).toContain('garden_id=7');
    });

    it('swaps the @ text for the crop name, shows the link, and does not save yet', async () => {
      await edit();
      await type(editBox(), 'Water the @tom');
      press(editBox(), 'Enter');

      expect(editBox().value).toBe('Water the tomato ');
      expect(water().querySelector('.notepad-edit-link').textContent).toContain('Planting: tomato');
      expect(saves()).toHaveLength(0);
      expect(water().classList.contains('editing')).toBe(true);
    });

    it('saves the link with the name', async () => {
      await edit();
      await type(editBox(), 'Water the @tom');
      press(editBox(), 'Enter');
      press(editBox(), 'Enter');
      await vi.advanceTimersByTimeAsync(10);

      const [url, options_] = saves()[0];
      expect(url).toBe('/jobs/water');
      expect(options_.body.get('job[name]')).toBe('Water the tomato');
      expect(options_.body.get('job[jobbable_type]')).toBe('Planting');
      expect(options_.body.get('job[jobbable_id]')).toBe('42');
    });

    it('saves a bed link with the name', async () => {
      fetchMock.mockImplementation((url) => (
        url.includes('/jobs/suggestions') ?
          Promise.resolve({ok: true, json: () => Promise.resolve([bed])}) :
          Promise.resolve(answer())
      ));
      await edit();
      await type(editBox(), 'Weed the @left');
      press(editBox(), 'Enter');
      press(editBox(), 'Enter');
      await vi.advanceTimersByTimeAsync(10);

      const [url, options_] = saves()[0];
      expect(url).toBe('/jobs/water');
      expect(options_.body.get('job[name]')).toBe('Weed the left bed');
      expect(options_.body.get('job[garden_id]')).toBe('10');
      expect(options_.body.get('job[jobbable_type]')).toBe('');
      expect(options_.body.get('job[jobbable_id]')).toBe('');
    });

    it('closes the list on Escape, and cancels the edit on the next', async () => {
      await edit();
      await type(editBox(), 'Water the @tom');
      press(editBox(), 'Escape');

      expect(options().hidden).toBe(true);
      expect(water().classList.contains('editing')).toBe(true);

      press(editBox(), 'Escape');
      expect(water().classList.contains('editing')).toBe(false);
      expect(saves()).toHaveLength(0);
    });

    it('clears the list and the link when the edit is cancelled', async () => {
      await edit();
      await type(editBox(), 'Water the @tom');
      press(editBox(), 'Enter');
      press(editBox(), 'Escape');

      expect(document.getElementById('notepad-edit-suggestions')).toBeNull();
      expect(water().querySelector('.notepad-edit-link')).toBeNull();
    });
  });
});
