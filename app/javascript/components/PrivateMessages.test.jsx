import {act, fireEvent, render, screen, waitFor} from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import {afterEach, beforeEach, describe, expect, it, vi} from 'vitest';

import PrivateMessages from './PrivateMessages';

const labels = {
  about: 'About', back: 'Back', choose: 'Choose one', delete: 'Trash it', empty: 'No messages', empty_trash: 'Trash is empty',
  error: 'Could not', markdown: 'Markdown', messages: 'Messages', more: 'More', placeholder: 'Write a reply',
  reply_label: 'Your reply', reply_publicly: 'Reply publicly', restore: 'Restore', send: 'Send', trash: 'Trash', unread: 'Unread',
};
const robin = {id: 2, name: 'Robin', url: '/members/robin', avatar: '/robin.png'};

function conversation(id, props = {}) {
  return {id, subject: `Subject ${id}`, url: `/conversations/${id}`, people: [robin], snippet: `Snippet ${id}`,
    when: '2 hours ago', at: '2026-12-09T01:00:00Z', unread: false, trashed: false, ...props};
}

function thread(id, props = {}) {
  return {...conversation(id), topic: null, messages: [
    {id: 11, mine: false, sender: robin, body_html: '<p>Hello there</p>', when: '3 hours ago', at: '2026-12-09T00:00:00Z'},
  ], ...props};
}

function island(props = {}) {
  return render(<PrivateMessages box="messages" conversations={[conversation(1, {unread: true}), conversation(2)]}
    page={1} totalPages={1} thread={null} labels={labels} {...props} />);
}

function stubFetch(data, ok = true, status = 200) {
  const fetch = vi.fn().mockResolvedValue({ok, status, json: async () => data});
  vi.stubGlobal('fetch', fetch);
  return fetch;
}

describe('PrivateMessages', () => {
  beforeEach(() => {
    window.history.replaceState({}, '', '/conversations');
    window.HTMLElement.prototype.scrollIntoView = vi.fn();
  });
  afterEach(() => vi.unstubAllGlobals());

  it('lists the conversations', () => {
    island();
    expect(screen.getByText('Subject 1')).toBeInTheDocument();
  });

  it('marks an unread conversation', () => {
    island();
    expect(screen.getAllByRole('img', {name: 'Unread'})).toHaveLength(1);
  });

  it('says when there are no messages', () => {
    island({conversations: []});
    expect(screen.getByText('No messages')).toBeInTheDocument();
  });

  it('asks to choose one when none is open', () => {
    island();
    expect(screen.getByText('Choose one')).toBeInTheDocument();
  });

  it('opens a conversation as a thread', async () => {
    stubFetch(thread(1));
    island();
    await userEvent.click(screen.getByRole('link', {name: /Subject 1/}));
    expect(await screen.findByText('Hello there')).toBeInTheDocument();
  });

  it.each([{ctrlKey: true}, {metaKey: true}, {shiftKey: true}, {altKey: true}, {button: 1}])(
    'leaves a modified or non-primary click to the browser (%j)', (modifiers) => {
      island();
      const link = screen.getByRole('link', {name: /Subject 1/});
      const click = new MouseEvent('click', {bubbles: true, cancelable: true, button: 0, ...modifiers});
      // Observe cancellation before suppressing jsdom’s unsupported browser navigation.
      let prevented;
      window.addEventListener('click', (event) => {
        prevented = event.defaultPrevented;
        event.preventDefault();
      }, {once: true});

      fireEvent(link, click);

      expect(prevented).toBe(false);
    },
  );

  it('changes the address when one is opened', async () => {
    stubFetch(thread(1));
    island();
    await userEvent.click(screen.getByRole('link', {name: /Subject 1/}));
    await screen.findByText('Hello there');
    expect(window.location.pathname).toBe('/conversations/1');
  });

  it('ignores an earlier selection that finishes after a later one', async () => {
    const responses = {};
    vi.stubGlobal('fetch', vi.fn().mockImplementation((url) => new Promise((resolve) => { responses[url] = resolve; })));
    island();
    await userEvent.click(screen.getByRole('link', {name: /Subject 1/}));
    await userEvent.click(screen.getByRole('link', {name: /Subject 2/}));
    responses['/conversations/2']({ok: true, json: async () => thread(2)});
    await screen.findByText('Hello there');
    await act(async () => { responses['/conversations/1']({ok: true, json: async () => thread(1)}); });

    expect(window.location.pathname).toBe('/conversations/2');
    expect(screen.getByLabelText('Your reply')).toBeInTheDocument();
  });

  it('clears the unread mark once it is open', async () => {
    stubFetch(thread(1));
    island();
    await userEvent.click(screen.getByRole('link', {name: /Subject 1/}));
    await waitFor(() => expect(screen.queryByRole('img', {name: 'Unread'})).not.toBeInTheDocument());
  });

  it('shows a conversation that came with the page', () => {
    island({thread: thread(2)});
    expect(screen.getByText('Hello there')).toBeInTheDocument();
  });

  it('sends a reply into the thread', async () => {
    const fetch = stubFetch({id: 12, mine: true, sender: {...robin, id: 1, name: 'Me'}, body_html: '<p>Thanks</p>', when: 'just now', at: '2026-12-09T02:00:00Z'}, true, 201);
    island({thread: thread(2)});
    await userEvent.type(screen.getByLabelText('Your reply'), 'Thanks');
    await userEvent.click(screen.getByRole('button', {name: 'Send'}));
    expect(await screen.findByText('Thanks', {selector: 'p'})).toBeInTheDocument();
    expect(JSON.parse(fetch.mock.calls[0][1].body)).toEqual({conversation_id: 2, body: 'Thanks'});
  });

  it('does not show a reply in a different thread opened while sending', async () => {
    let finishReply;
    const fetch = vi.fn().mockImplementation((url) => (url === '/messages.json'
      ? new Promise((resolve) => { finishReply = resolve; })
      : Promise.resolve({ok: true, json: async () => thread(1)})));
    vi.stubGlobal('fetch', fetch);
    island({thread: thread(2)});
    await userEvent.type(screen.getByLabelText('Your reply'), 'Thanks');
    await userEvent.click(screen.getByRole('button', {name: 'Send'}));
    await userEvent.click(screen.getByRole('link', {name: /Subject 1/}));
    await screen.findByText('Hello there');
    finishReply({ok: true, json: async () => ({id: 12, body_html: '<p>Thanks</p>', when: 'just now', at: '2026-12-09T02:00:00Z'})});

    await screen.findByText('Thanks');
    expect(screen.queryByText('Thanks', {selector: 'p'})).not.toBeInTheDocument();
  });

  it('does not reopen a thread closed while sending', async () => {
    let finishReply;
    vi.stubGlobal('fetch', vi.fn().mockImplementation(() => new Promise((resolve) => { finishReply = resolve; })));
    island({thread: thread(2)});
    await userEvent.type(screen.getByLabelText('Your reply'), 'Thanks');
    await userEvent.click(screen.getByRole('button', {name: 'Send'}));
    await userEvent.click(screen.getByRole('button', {name: 'Back'}));
    finishReply({ok: true, json: async () => ({id: 12, body_html: '<p>Thanks</p>', when: 'just now', at: '2026-12-09T02:00:00Z'})});

    await screen.findByText('Thanks');
    expect(screen.getByText('Choose one')).toBeInTheDocument();
  });

  it('shows why a reply was not sent', async () => {
    stubFetch({errors: ['Body is too long']}, false, 422);
    island({thread: thread(2)});
    await userEvent.type(screen.getByLabelText('Your reply'), 'Thanks');
    await userEvent.click(screen.getByRole('button', {name: 'Send'}));
    expect(await screen.findByRole('alert')).toHaveTextContent('Body is too long');
  });

  it('does not send an empty reply', () => {
    island({thread: thread(2)});
    expect(screen.getByRole('button', {name: 'Send'})).toBeDisabled();
  });

  it('takes a conversation out of the list when it is trashed', async () => {
    stubFetch({});
    island({thread: thread(2)});
    await userEvent.click(screen.getByRole('button', {name: 'Trash it'}));
    await waitFor(() => expect(screen.queryByText('Subject 2')).not.toBeInTheDocument());
  });

  it('switches to the trash', async () => {
    stubFetch({conversations: [conversation(3)], page: 1, total_pages: 1, unread: 0});
    island();
    await userEvent.click(screen.getByRole('tab', {name: 'Trash'}));
    expect(await screen.findByText('Subject 3')).toBeInTheDocument();
  });

  it('shows more of the list', async () => {
    stubFetch({conversations: [conversation(3)], page: 2, total_pages: 2, unread: 0});
    island({totalPages: 2});
    await userEvent.click(screen.getByRole('button', {name: 'More'}));
    expect(await screen.findByText('Subject 3')).toBeInTheDocument();
  });
});
