# frozen_string_literal: true

# Someone mentioned the member in a post. The record is the post.
class MentionNotifier < ApplicationNotifier
  def acting_member
    record&.author
  end

  def body
    record&.body
  end
end
