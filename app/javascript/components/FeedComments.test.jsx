import {render, screen} from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import {afterEach, describe, expect, it, vi} from 'vitest';

import FeedComments from './FeedComments';

const labels = {comment: 'Comment', earlier: 'View earlier comments', all: 'View all comments', placeholder: 'Write a comment', post: 'Post', error: 'Could not post'};
const member = {name: 'Robin', avatar: '/robin.png'};

function comment(id, text) {
  return {id, author: `Gardener ${id}`, author_url: `/members/${id}`, avatar: `/${id}.png`, body_html: `<p>${text}</p>`, when: '2 hours ago'};
}

function thread(props = {}) {
  return render(
    <FeedComments commentableType="Planting" commentableId={7} comments={[]} total={0} allUrl="/plantings/7#comments"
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

  describe('collapsed', () => {
    it('is only a button at first', () => {
      thread({collapsed: true, comments: [comment(1, 'one')], total: 1});
      expect(screen.queryByRole('textbox')).not.toBeInTheDocument();
    });

    it('says how many comments there are', () => {
      thread({collapsed: true, comments: [comment(1, 'one')], total: 1});
      expect(screen.getByRole('button', {name: 'Comment (1)'})).toBeInTheDocument();
    });

    it('opens the thread when pressed', async () => {
      thread({collapsed: true, comments: [comment(1, 'one')], total: 1});
      await userEvent.click(screen.getByRole('button', {name: 'Comment (1)'}));
      expect(screen.getByRole('textbox')).toBeInTheDocument();
    });

    it('gives its place on the page the room while it is open', async () => {
      const {container} = render(
        <div className="neighbours-photo">
          <FeedComments commentableType="Photo" commentableId={3} comments={[]} total={0} allUrl="/photos/3" member={member} labels={labels} collapsed />
        </div>,
      );
      await userEvent.click(screen.getByRole('button', {name: 'Comment'}));
      expect(container.firstChild).toHaveClass('is-open');
    });
  });

  it('shows the latest two comments', () => {
    thread({comments: [comment(1, 'one'), comment(2, 'two'), comment(3, 'three')], total: 3});
    expect(screen.getAllByRole('listitem').map((item) => item.textContent)).toEqual([
      expect.stringContaining('two'), expect.stringContaining('three'),
    ]);
  });

  it('offers the earlier comments when there are more', () => {
    thread({comments: [comment(1, 'one'), comment(2, 'two'), comment(3, 'three')], total: 3});
    expect(screen.getByRole('button', {name: 'View earlier comments'})).toBeInTheDocument();
  });

  it('shows them all once asked', async () => {
    thread({comments: [comment(1, 'one'), comment(2, 'two'), comment(3, 'three')], total: 3});
    await userEvent.click(screen.getByRole('button', {name: 'View earlier comments'}));
    expect(screen.getAllByRole('listitem')).toHaveLength(3);
  });

  it('has no button for earlier comments when all are showing', () => {
    thread({comments: [comment(1, 'one')], total: 1});
    expect(screen.queryByRole('button', {name: 'View earlier comments'})).not.toBeInTheDocument();
  });

  it('links to the page for comments it was not given', () => {
    thread({comments: [comment(1, 'one')], total: 40});
    expect(screen.getByRole('link', {name: 'View all comments'})).toHaveAttribute('href', '/plantings/7#comments');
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
});
