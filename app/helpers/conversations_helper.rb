# frozen_string_literal: true

# Private messages as the inbox draws them in the browser: plain data for the React components.
module ConversationsHelper
  SNIPPET = 100

  LABELS = %i(about back choose delete empty empty_trash error markdown messages more placeholder reply_label
              reply_publicly restore send trash unread).freeze

  # What the private messages island starts with: the page of the list, and the conversation if one is open.
  def private_messages_props(conversations, box:, conversation: nil)
    { box: box, page: conversations.current_page, totalPages: conversations.total_pages,
      conversations: conversations.map { |item| conversation_json(item, current_member) },
      thread: (thread_json(conversation, current_member) if conversation),
      labels: LABELS.index_with { |key| t("conversations.labels.#{key}") } }
  end

  # Who someone is, as a name and a face. A member who has left is no one in particular.
  def person_json(member)
    gone = member.discarded?
    { id: member.id, name: gone ? t('comments.single.deleted_member') : member.login_name,
      url: (member_path(member) unless gone), avatar: avatar_uri(member, 64) }
  end

  # A line in the list: who it is with, what it is about, the last of what was said, and whether it is news.
  def conversation_json(conversation, member)
    participant = conversation.participant_for(member)
    last = conversation.last_message
    { id: conversation.id, subject: conversation.subject, url: conversation_path(conversation),
      people: people_json(conversation, member), snippet: (message_snippet(last) if last),
      when: ago_in_words(conversation.last_message_at), at: conversation.last_message_at.iso8601,
      unread: participant.unread?, trashed: participant.trashed? }
  end

  # A conversation with everything said in it.
  def thread_json(conversation, member)
    messages = conversation.messages.includes(:sender).map { |message| message_json(message, member) }
    conversation_json(conversation, member).merge(topic: topic_json(conversation.topic), messages:)
  end

  def message_json(message, member)
    { id: message.id, mine: message.sender_id == member.id, sender: person_json(message.sender),
      body_html: message_html(message), when: ago_in_words(message.created_at), at: message.created_at.iso8601 }
  end

  # What a conversation is about, and where to answer it in public.
  def topic_json(topic)
    return unless topic

    { label: topic.to_s, url: polymorphic_path(topic),
      public_url: polymorphic_path(topic, anchor: topic.is_a?(Photo) ? 'comments' : 'new-comment') }
  end

  # A message's body as HTML, as a comment's is.
  def message_html(message)
    Kramdown::Document.new(strip_tags(markdownify(message.body))).to_html.html_safe # rubocop:disable Rails/OutputSafety
  end

  private

  # The others in it, as the one looking at it does not need to be told they are in it.
  def people_json(conversation, member)
    others = conversation.participants.map(&:member).reject { |other| other.id == member.id }
    (others.presence || [member]).map { |other| person_json(other) }
  end

  def message_snippet(message)
    truncate(strip_tags(markdownify(message.body)).squish, length: SNIPPET)
  end
end
