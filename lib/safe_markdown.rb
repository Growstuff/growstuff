# frozen_string_literal: true

require 'kramdown'
require 'loofah'
require 'tilt'

# Markdown that people have written, as HTML that is safe to show. Kramdown makes a link to whatever address it is
# given, including one that runs a script, and lets Markdown set attributes. So what it makes is cleaned by Loofah,
# which keeps only the tags, attributes and kinds of address it knows to be safe.
module SafeMarkdown
  # Kramdown's codes for plain quotes, as they were typed.
  PLAIN_QUOTES = [39, 39, 34, 34].freeze

  def self.to_html(text, **options)
    html = Kramdown::Document.new(text, options).to_html
    Loofah.html5_fragment(html).scrub!(:strip).to_s
  end

  # What Haml's :markdown and :escaped_markdown filters render with, through Tilt.
  Template = Tilt::StaticTemplate.subclass { SafeMarkdown.to_html(@data, smart_quotes: PLAIN_QUOTES.dup) }

  Tilt.register(Template, 'markdown', 'mkd', 'md')
end
