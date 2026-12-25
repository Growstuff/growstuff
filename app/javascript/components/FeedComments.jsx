import React, {useEffect, useState} from 'react';

import {postJson} from '../api';

const SHOWN = 2;

// A link to one comment, "#comment-12", is for the page to scroll to once it
// has been drawn here. Which of the comments it is, or -1.
function linkedIndex(list) {
  return list.findIndex((comment) => window.location.hash === `#comment-${comment.id}`);
}

// The comments under an entry in the friends and neighbours feed, as Facebook
// does them: the latest couple, a button for the earlier ones, and a box to add
// one without leaving the feed. `comments` are as CommentsHelper#comment_json
// draws them, oldest first. Without a `member`, nobody is signed in to write
// one, so there is no box.
export default function FeedComments({commentableType, commentableId, comments: given, member, labels}) {
  const [comments, setComments] = useState(given);
  // Earlier comments are folded away, unless a link is to one of them.
  const [expanded, setExpanded] = useState(() => {
    const index = linkedIndex(given);
    return index !== -1 && index < given.length - SHOWN;
  });
  const [body, setBody] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);

  useEffect(() => {
    const index = linkedIndex(given);
    if (index !== -1) document.getElementById(`comment-${given[index].id}`)?.scrollIntoView();
  }, []);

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
    // Enter that confirms an input method's candidate is not the end of the comment. Safari has finished
    // composing by the time of the key press, but still gives it the key code 229.
    if (event.nativeEvent.isComposing || event.keyCode === 229) return;
    if (event.key === 'Enter' && !event.shiftKey) submit(event);
  }

  return (
    <div className="feed-comments">
      {hidden > 0 && (
        <button type="button" className="feed-comments-more" onClick={() => setExpanded(true)}>{labels.earlier}</button>
      )}
      {visible.length > 0 && (
        <ul className="feed-comments-list">
          {visible.map((comment) => (
            <li key={comment.id} id={`comment-${comment.id}`} className="feed-comment">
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
      {member && (
        <form className="feed-comment-form" onSubmit={submit}>
          <img className="feed-comment-avatar" src={member.avatar} alt="" width="32" height="32" />
          <textarea
            rows="1"
            value={body}
            placeholder={labels.placeholder}
            aria-label={labels.placeholder}
            onChange={(event) => setBody(event.target.value)}
            onKeyDown={enterToPost}
          />
          <button type="submit" className="btn btn-sm btn-primary" disabled={busy || !body.trim()}>{labels.post}</button>
        </form>
      )}
      {error && <p className="feed-comments-error" role="alert">{error}</p>}
    </div>
  );
}
