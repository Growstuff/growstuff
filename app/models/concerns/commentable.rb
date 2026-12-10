# frozen_string_literal: true

# Something people can comment on. Add it to Comment::COMMENTABLE_TYPES too, and give it an author to
# tell and a subject to say what was commented on.
module Commentable
  extend ActiveSupport::Concern

  included do
    has_many :comments, as: :commentable, dependent: :destroy
    # The notifications about it: that someone commented, or mentioned the member in it.
    has_many :noticed_events, as: :record, class_name: 'Noticed::Event', dependent: :destroy
  end
end
