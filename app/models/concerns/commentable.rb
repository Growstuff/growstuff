# frozen_string_literal: true

# Something people can comment on. Add it to Comment::COMMENTABLE_TYPES too, and give it an author to
# tell and a subject to say what was commented on.
module Commentable
  extend ActiveSupport::Concern

  included do
    has_many :comments, as: :commentable, dependent: :destroy
  end
end
