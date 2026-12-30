import React from 'react';

// The conversations of a member's private messages, newest first: who it is with, what it is about, the last of
// what was said and when. An unread one is bold, with a dot. Each is a link to its own page, which does the same
// as choosing it here, so one can be opened in a new tab.
export default function ConversationList({conversations, selectedId, box, labels, loading, hasMore, onSelect, onBox, onMore}) {
  return (
    <div className="pm-list">
      <div className="pm-tabs" role="tablist">
        {['messages', 'trash'].map((name) => (
          <button key={name} type="button" role="tab" aria-selected={box === name}
            className={`pm-tab${box === name ? ' active' : ''}`} onClick={() => onBox(name)}>
            <i className={`fas ${name === 'trash' ? 'fa-trash' : 'fa-envelope'}`} aria-hidden="true" /> {labels[name]}
          </button>
        ))}
      </div>
      {conversations.length === 0 && !loading && (
        <p className="pm-empty">{box === 'trash' ? labels.empty_trash : labels.empty}</p>
      )}
      <ul className="pm-conversations">
        {conversations.map((conversation) => {
          const person = conversation.people[0];
          return (
            <li key={conversation.id}>
              <a href={conversation.url} aria-current={conversation.id === selectedId ? 'true' : undefined}
                className={`pm-conversation${conversation.id === selectedId ? ' selected' : ''}${conversation.unread ? ' unread' : ''}`}
                onClick={(event) => {
                  if (event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;

                  event.preventDefault();
                  onSelect(conversation.id);
                }}>
                <img className="pm-avatar" src={person.avatar} alt="" width="40" height="40" />
                <span className="pm-conversation-text">
                  <span className="pm-conversation-top">
                    <span className="pm-people">{conversation.people.map((other) => other.name).join(', ')}</span>
                    <time className="pm-when" dateTime={conversation.at}>{conversation.when}</time>
                  </span>
                  <span className="pm-subject">{conversation.subject}</span>
                  <span className="pm-snippet">{conversation.snippet}</span>
                </span>
                {conversation.unread && <span className="pm-dot" role="img" aria-label={labels.unread} />}
              </a>
            </li>
          );
        })}
      </ul>
      {hasMore && (
        <p className="text-center">
          <button type="button" className="btn btn-outline-dark" disabled={loading} onClick={onMore}><i className="fas fa-chevron-down" aria-hidden="true" /> {labels.more}</button>
        </p>
      )}
    </div>
  );
}
