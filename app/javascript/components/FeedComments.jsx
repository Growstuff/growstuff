import React, {useEffect, useRef, useState} from 'react';

import {postJson} from '../api';

const SHOWN = 2;

// The comments under an entry in the friends and neighbours feed, as Facebook
// does them: the latest couple, a button for the earlier ones we were given, a
// link to the page for any beyond those, and a box to add one without leaving
// the feed. `comments` are as CommentsHelper#comment_json draws them, oldest
// first; `total` is how many there are, which may be more than we were given.
// `collapsed` is for a photo among others: just a "Comment" button until it is
// pressed, and the photo's place on the page gets the class "is-open" while it
// is open, so it can have the room.
export default function FeedComments({commentableType, commentableId, comments: given, total: givenTotal, allUrl, member, labels, collapsed = false}) {
  const [comments, setComments] = useState(given);
  const [total, setTotal] = useState(givenTotal);
  const [expanded, setExpanded] = useState(false);
  const [body, setBody] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);
  const [open, setOpen] = useState(!collapsed);
  const element = useRef(null);

  useEffect(() => {
    const place = element.current && element.current.closest('.neighbours-photo');
    if (place) place.classList.toggle('is-open', collapsed && open);
  }, [collapsed, open]);

  const visible = expanded ? comments : comments.slice(-SHOWN);
  const hidden = comments.length - visible.length;

  async function submit(event) {
    event.preventDefault();
    if (busy || !body.trim()) return;

    setBusy(true);
    setError(null);
    try {
      const {ok, data} = await postJson('/comments.json', {comment: {body, commentable_id: commentableId, commentable_type: commentableType}});
      if (ok && data) {
        setComments((existing) => [...existing, data]);
        setTotal((count) => count + 1);
        setBody('');
      } else {
        setError((data && data.errors && data.errors[0]) || labels.error);
      }
    } catch (failure) {
      setError(labels.error);
    } finally {
      setBusy(false);
    }
  }

  function enterToPost(event) {
    if (event.key === 'Enter' && !event.shiftKey) submit(event);
  }

  if (!open) {
    return (
      <div className="feed-comments feed-comments-closed" ref={element}>
        <button type="button" className="feed-comments-toggle" onClick={() => setOpen(true)}>
          {total > 0 ? `${labels.comment} (${total})` : labels.comment}
        </button>
      </div>
    );
  }

  return (
    <div className="feed-comments" ref={element}>
      {hidden > 0 && (
        <button type="button" className="feed-comments-more" onClick={() => setExpanded(true)}>{labels.earlier}</button>
      )}
      {total > comments.length && hidden === 0 && (
        <a className="feed-comments-more" href={allUrl}>{labels.all}</a>
      )}
      {visible.length > 0 && (
        <ul className="feed-comments-list">
          {visible.map((comment) => (
            <li key={comment.id} className="feed-comment">
              <img className="feed-comment-avatar" src={comment.avatar} alt="" width="32" height="32" />
              <div>
                <div className="feed-comment-bubble">
                  {comment.author_url ? <a className="fw-bold" href={comment.author_url}>{comment.author}</a> : <strong>{comment.author}</strong>}
                  <div className="feed-comment-body" dangerouslySetInnerHTML={{__html: comment.body_html}} />
                </div>
                <small className="feed-comment-when">{comment.when}</small>
              </div>
            </li>
          ))}
        </ul>
      )}
      <form className="feed-comment-form" onSubmit={submit}>
        {member && <img className="feed-comment-avatar" src={member.avatar} alt="" width="32" height="32" />}
        <textarea
          rows="1"
          autoFocus={collapsed}
          value={body}
          placeholder={labels.placeholder}
          aria-label={labels.placeholder}
          onChange={(event) => setBody(event.target.value)}
          onKeyDown={enterToPost}
        />
        <button type="submit" className="btn btn-sm btn-primary" disabled={busy || !body.trim()}>{labels.post}</button>
      </form>
      {error && <p className="feed-comments-error" role="alert">{error}</p>}
    </div>
  );
}
