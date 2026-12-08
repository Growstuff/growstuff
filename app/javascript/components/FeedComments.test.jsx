import {fireEvent, render, screen} from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import {afterEach, beforeEach, describe, expect, it, vi} from 'vitest';

import FeedComments from './FeedComments';

const labels = {earlier: 'View earlier comments', placeholder: 'Write a comment', post: 'Post', error: 'Could not post'};
const member = {name: 'Robin', avatar: '/robin.png'};

function comment(id, text) {
  return {id, author: `Gardener ${id}`, author_url: `/members/${id}`, avatar: `/${id}.png`, body_html: `<p>${text}</p>`, when: '2 hours ago'};
}

function thread(props = {}) {
  return render(
    <FeedComments commentableType="Planting" commentableId={7} comments={[]}
      member={member} labels={labels} {...props} />,
  );
}

function stubReply(ok, status, data) {
  const fetch = vi.fn().mockResolvedValue({ok, status, json: async () => data});
  vi.stubGlobal('fetch', fetch);
  return fetch;
}

describe('FeedComments', () => {
  afterEach(() => vi.unstubAllGlobals());

  it('shows the latest two comments', () => {
    thread({comments: [comment(1, 'one'), comment(2, 'two'), comment(3, 'three')]});
    expect(screen.getAllByRole('listitem').map((item) => item.textContent)).toEqual([
      expect.stringContaining('two'), expect.stringContaining('three'),
    ]);
  });

  it('offers the earlier comments when there are more', () => {
    thread({comments: [comment(1, 'one'), comment(2, 'two'), comment(3, 'three')]});
    expect(screen.getByRole('button', {name: 'View earlier comments'})).toBeInTheDocument();
  });

  it('shows them all once asked', async () => {
    thread({comments: [comment(1, 'one'), comment(2, 'two'), comment(3, 'three')]});
    await userEvent.click(screen.getByRole('button', {name: 'View earlier comments'}));
    expect(screen.getAllByRole('listitem')).toHaveLength(3);
  });

  it('has no button for earlier comments when all are showing', () => {
    thread({comments: [comment(1, 'one')]});
    expect(screen.queryByRole('button', {name: 'View earlier comments'})).not.toBeInTheDocument();
  });

  it('does not post on the Enter that confirms an input method\'s candidate', async () => {
    const fetch = stubReply(true, 201, comment(9, 'nice'));
    thread();
    await userEvent.type(screen.getByRole('textbox'), 'nice');
    fireEvent.keyDown(screen.getByRole('textbox'), {key: 'Enter', isComposing: true});
    expect(fetch).not.toHaveBeenCalled();
  });

  it('does not post on the Enter Safari sends after composing', async () => {
    const fetch = stubReply(true, 201, comment(9, 'nice'));
    thread();
    await userEvent.type(screen.getByRole('textbox'), 'nice');
    fireEvent.keyDown(screen.getByRole('textbox'), {key: 'Enter', keyCode: 229});
    expect(fetch).not.toHaveBeenCalled();
  });

  it('cannot post a blank comment', () => {
    thread();
    expect(screen.getByRole('button', {name: 'Post'})).toBeDisabled();
  });

  it('posts the comment on the thing', async () => {
    const fetch = stubReply(true, 201, comment(9, 'nice'));
    thread();
    await userEvent.type(screen.getByRole('textbox'), 'nice');
    await userEvent.click(screen.getByRole('button', {name: 'Post'}));
    expect(JSON.parse(fetch.mock.calls[0][1].body)).toEqual({comment: {body: 'nice', commentable_id: 7, commentable_type: 'Planting'}});
  });

  it('adds the comment below, and empties the box', async () => {
    stubReply(true, 201, comment(9, 'nice'));
    thread();
    await userEvent.type(screen.getByRole('textbox'), 'nice');
    await userEvent.click(screen.getByRole('button', {name: 'Post'}));
    expect(await screen.findByText('nice')).toBeInTheDocument();
    expect(screen.getByRole('textbox')).toHaveValue('');
  });

  it('says why when it is refused', async () => {
    stubReply(false, 422, {errors: ['You cannot comment here']});
    thread();
    await userEvent.type(screen.getByRole('textbox'), 'nice');
    await userEvent.click(screen.getByRole('button', {name: 'Post'}));
    expect(await screen.findByRole('alert')).toHaveTextContent('You cannot comment here');
  });

  it('keeps what was typed when it is refused', async () => {
    stubReply(false, 422, {errors: ['No']});
    thread();
    await userEvent.type(screen.getByRole('textbox'), 'nice');
    await userEvent.click(screen.getByRole('button', {name: 'Post'}));
    await screen.findByRole('alert');
    expect(screen.getByRole('textbox')).toHaveValue('nice');
  });

  it('has no box to write in when nobody is signed in', () => {
    thread({member: null});
    expect(screen.queryByRole('textbox')).not.toBeInTheDocument();
  });

  describe('when linked to a comment', () => {
    const scrollIntoView = vi.fn();

    beforeEach(() => { window.HTMLElement.prototype.scrollIntoView = scrollIntoView; });
    afterEach(() => { window.location.hash = ''; scrollIntoView.mockClear(); });

    it('shows an earlier comment that is linked to', () => {
      window.location.hash = '#comment-1';
      thread({comments: [comment(1, 'oldest'), comment(2, 'middle'), comment(3, 'newest')]});
      expect(screen.getByText('oldest')).toBeInTheDocument();
    });

    it('scrolls to it', () => {
      window.location.hash = '#comment-3';
      thread({comments: [comment(1, 'oldest'), comment(2, 'middle'), comment(3, 'newest')]});
      expect(scrollIntoView).toHaveBeenCalledTimes(1);
    });
  });
});
