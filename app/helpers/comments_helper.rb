# frozen_string_literal: true

module CommentsHelper
  # A comment as the feed draws it: who said it, in HTML, and how long ago.
  def comment_json(comment)
    author = comment.author
    gone = author.discarded?
    { id: comment.id, author: gone ? t('comments.single.deleted_member') : author.login_name,
      author_url: (member_path(author) unless gone), avatar: avatar_uri(author, 64),
      body_html: markdown_html(comment.body), when: ago_in_words(comment.created_at) }
  end
end
