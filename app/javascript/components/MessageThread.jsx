import React, {useEffect, useRef, useState} from 'react';

// One conversation as a thread: the messages in order, yours on the right and theirs on the left with their face,
// a day heading where the day changes, and a box at the bottom to reply. Enter sends, and shift and enter makes a
// new line. `thread` is as ConversationsHelper#thread_json draws it. `onSend` resolves to an error to show, or
// nothing when the message was sent.
export default function MessageThread({thread, labels, onBack, onSend, onTrash, onRestore}) {
  const [body, setBody] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);
  const end = useRef(null);

  // A link to one message, "#message-12", is where to start; otherwise the latest is.
  useEffect(() => {
    const linked = window.location.hash && document.getElementById(window.location.hash.slice(1));
    if (linked && linked.scrollIntoView) linked.scrollIntoView();
    else if (end.current && end.current.scrollIntoView) end.current.scrollIntoView();
  }, [thread.id, thread.messages.length]);

  async function submit(event) {
    event.preventDefault();
    if (busy || !body.trim()) return;

    setBusy(true);
    setError(null);
    try {
      const failure = await onSend(body);
      if (failure) setError(failure);
      else setBody('');
    } finally {
      setBusy(false);
    }
  }

  function enterToSend(event) {
    // Enter that confirms an input method's candidate is not the end of the message.
    if (event.nativeEvent.isComposing || event.keyCode === 229) return;
    if (event.key === 'Enter' && !event.shiftKey) submit(event);
  }

  let day = null;
  let sender = null;
  const items = thread.messages.map((message) => {
    const heading = new Date(message.at).toLocaleDateString(undefined, {weekday: 'long', day: 'numeric', month: 'long'});
    const newDay = heading !== day;
    const grouped = !newDay && sender === message.sender.id;
    day = heading;
    sender = message.sender.id;
    return (
      <React.Fragment key={message.id}>
        {newDay && <li className="pm-day" role="separator">{heading}</li>}
        <li id={`message-${message.id}`} className={`pm-message ${message.mine ? 'mine' : 'theirs'}${grouped ? ' grouped' : ''}`}>
          {!message.mine && (grouped
            ? <span className="pm-avatar-space" />
            : <img className="pm-avatar" src={message.sender.avatar} alt="" width="32" height="32" />)}
          <div className="pm-bubble">
            {!message.mine && !grouped && (message.sender.url
              ? <a className="pm-sender fw-bold" href={message.sender.url}>{message.sender.name}</a>
              : <strong className="pm-sender">{message.sender.name}</strong>)}
            <div className="pm-body" dangerouslySetInnerHTML={{__html: message.body_html}} />
            <time className="pm-message-when" dateTime={message.at}>{message.when}</time>
          </div>
        </li>
      </React.Fragment>
    );
  });

  return (
    <div className="pm-thread">
      <header className="pm-thread-header">
        <button type="button" className="pm-back btn btn-link" onClick={onBack}><i className="fas fa-arrow-left" aria-hidden="true" /> {labels.back}</button>
        <div className="pm-thread-title">
          <h1 className="h4 mb-0">{thread.subject}</h1>
          <span className="pm-thread-people text-muted">
            {thread.people.map((person, index) => (
              <React.Fragment key={person.id}>
                {index > 0 && ', '}
                {person.url ? <a href={person.url}>{person.name}</a> : person.name}
              </React.Fragment>
            ))}
          </span>
        </div>
        {thread.trashed
          ? <button type="button" className="btn btn-outline-dark" onClick={onRestore}><i className="fas fa-undo" aria-hidden="true" /> {labels.restore}</button>
          : <button type="button" className="btn btn-outline-dark" onClick={onTrash}><i className="fas fa-trash" aria-hidden="true" /> {labels.delete}</button>}
      </header>
      {thread.topic && (
        <p className="pm-topic">
          {labels.about} <a href={thread.topic.url}>{thread.topic.label}</a>
          {' '}<a className="btn btn-sm btn-outline-primary" href={thread.topic.public_url}><i className="fas fa-reply" aria-hidden="true" /> {labels.reply_publicly}</a>
        </p>
      )}
      <ol className="pm-messages">
        {items}
        <li ref={end} className="pm-end" aria-hidden="true" />
      </ol>
      <form className="pm-reply" onSubmit={submit}>
        <label className="visually-hidden" htmlFor="pm-reply-body">{labels.reply_label}</label>
        <textarea id="pm-reply-body" className="form-control" rows="3" value={body} placeholder={labels.placeholder}
          onChange={(event) => setBody(event.target.value)} onKeyDown={enterToSend} />
        {error && <p className="text-danger mb-0" role="alert">{error}</p>}
        <div className="pm-reply-actions">
          <small className="text-muted">{labels.markdown}</small>
          <button type="submit" className="btn btn-primary" disabled={busy || !body.trim()}><i className="fas fa-paper-plane" aria-hidden="true" /> {labels.send}</button>
        </div>
      </form>
    </div>
  );
}
