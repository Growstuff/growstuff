# frozen_string_literal: true

# Someone commented on something of the member's. The record is what was commented on.
class CommentNotifier < ApplicationNotifier
  required_param :comment

  def acting_member
    comment&.author
  end

  def body
    comment&.body
  end

  def comment
    params[:comment]
  end

  notification_methods do
    delegate :comment, to: :event
  end
end
