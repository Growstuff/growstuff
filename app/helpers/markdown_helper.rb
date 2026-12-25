# frozen_string_literal: true

# Markdown that people have written, shown as it is safe to show it. See ApplicationHelper#markdownify.
module MarkdownHelper
  # Markdown as safe HTML: the tags in it are stripped, then it is rendered.
  def markdown_html(text)
    Kramdown::Document.new(strip_tags(markdownify(text))).to_html.html_safe # rubocop:disable Rails/OutputSafety
  end

  # The first words of some Markdown as plain text on one line.
  def plain_excerpt(text, length:)
    truncate(strip_tags(markdownify(text)).squish, length:)
  end
end
