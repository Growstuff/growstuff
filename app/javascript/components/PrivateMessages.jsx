import React, {useEffect, useRef, useState} from 'react';

import {getJson, patchJson, postJson} from '../api';
import ConversationList from './ConversationList';
import MessageThread from './MessageThread';

const THREAD = /^\/conversations\/(\d+)/;

// The address of the list, or of a conversation in it, in a box. The messages are the box there is no need to name.
function address(box, id) {
  const path = id ? `/conversations/${id}` : '/conversations';
  return box === 'trash' ? `${path}?box=trash` : path;
}

// A member's private messages: a list of their conversations and the one they have open as a thread beside it, or
// on a phone in place of it. Choosing one changes the address, so it can be linked to and the back button works.
// The first page of the list, and the open conversation if there is one, come with the page.
export default function PrivateMessages({box: initialBox, conversations: given, page: givenPage, totalPages: givenTotal, thread: givenThread, labels}) {
  const [box, setBox] = useState(initialBox);
  const [conversations, setConversations] = useState(given);
  const [page, setPage] = useState(givenPage);
  const [totalPages, setTotalPages] = useState(givenTotal);
  const [thread, setThread] = useState(givenThread);
  const [loading, setLoading] = useState(false);
  const [failed, setFailed] = useState(false);
  const boxRef = useRef(box);
  const selectionRef = useRef(0);
  boxRef.current = box;

  async function open(id, {push = true} = {}) {
    const selection = ++selectionRef.current;
    setFailed(false);
    const {ok, data} = await getJson(`/conversations/${id}`);
    if (selection !== selectionRef.current) return;
    if (!ok || !data) {
      setFailed(true);
      return;
    }
    setThread(data);
    setConversations((list) => list.map((item) => (item.id === id ? {...item, unread: false} : item)));
    if (push) window.history.pushState({}, '', address(boxRef.current, id));
  }

  function close({push = true} = {}) {
    ++selectionRef.current;
    setThread(null);
    if (push) window.history.pushState({}, '', address(boxRef.current));
  }

  // The back and forward buttons go between the list and the conversations that were open.
  useEffect(() => {
    function moved() {
      const match = window.location.pathname.match(THREAD);
      if (match) open(Number(match[1]), {push: false});
      else close({push: false});
    }
    window.addEventListener('popstate', moved);
    return () => window.removeEventListener('popstate', moved);
  }, []);

  // A page of a box's list. Asks for the one after the last unless it is a different box, and then it is the first.
  async function load(name, next) {
    setLoading(true);
    try {
      const {ok, data} = await getJson(`/conversations.json?box=${name}&page=${next}`);
      if (!ok || !data) return false;

      setConversations((list) => (next === 1 ? data.conversations : [...list, ...data.conversations]));
      setPage(data.page);
      setTotalPages(data.total_pages);
      return true;
    } finally {
      setLoading(false);
    }
  }

  async function changeBox(name) {
    if (name === box) return;
    const selection = ++selectionRef.current;
    if (!(await load(name, 1)) || selection !== selectionRef.current) return;

    setBox(name);
    setThread(null);
    window.history.pushState({}, '', address(name));
  }

  const more = () => load(box, page + 1);

  // Resolves to the reason it was not sent, or nothing.
  async function send(body) {
    const conversationId = thread.id;
    try {
      const {ok, data} = await postJson('/messages.json', {conversation_id: conversationId, body});
      if (!ok || !data) return (data && data.errors && data.errors[0]) || labels.error;

      setThread((current) => (current?.id === conversationId
        ? {...current, messages: [...current.messages, data]} : current));
      setConversations((list) => {
        const latest = list.find((item) => item.id === conversationId);
        if (!latest) return list;
        const snippet = new DOMParser().parseFromString(data.body_html, 'text/html').body.textContent.trim();
        return [{...latest, snippet, when: data.when, at: data.at}, ...list.filter((item) => item.id !== conversationId)];
      });
      return null;
    } catch (failure) {
      return labels.error;
    }
  }

  async function trash(trashed) {
    const {ok} = await patchJson(`/conversations/${thread.id}`, {trashed});
    if (!ok) return;
    setConversations((list) => list.filter((item) => item.id !== thread.id));
    close();
  }

  return (
    <div className="pm" data-pane={thread ? 'thread' : 'list'}>
      <ConversationList conversations={conversations} selectedId={thread && thread.id} box={box} labels={labels}
        loading={loading} hasMore={page < totalPages} onSelect={open} onBox={changeBox} onMore={more} />
      <div className="pm-pane">
        {failed && <p className="text-danger" role="alert">{labels.error}</p>}
        {thread
          ? <MessageThread key={thread.id} thread={thread} labels={labels} onBack={() => close()} onSend={send}
            onTrash={() => trash(true)} onRestore={() => trash(false)} />
          : <p className="pm-choose">{labels.choose}</p>}
      </div>
    </div>
  );
}
