# frozen_string_literal: true

module CommentsHelper
  # A comment's body as HTML, as the comment's own page shows it.
  def comment_html(comment)
    Kramdown::Document.new(strip_tags(markdownify(comment.body))).to_html.html_safe # rubocop:disable Rails/OutputSafety
  end

  # A comment as the feed draws it: who said it, in HTML, and how long ago.
  def comment_json(comment)
    author = comment.author
    gone = author.discarded?
    { id: comment.id, author: gone ? t('comments.single.deleted_member') : author.login_name,
      author_url: (member_path(author) unless gone), avatar: avatar_uri(author, 64),
      body_html: comment_html(comment), when: ago_in_words(comment.created_at) }
  end
end
