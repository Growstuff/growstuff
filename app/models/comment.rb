# frozen_string_literal: true

class Comment < ApplicationRecord
  include AnimalTaggable

  belongs_to :author, class_name: 'Member', inverse_of: :comments
  # What can be commented on. Observations, jobs and days have no page of their own: see the redirects in routes.
  COMMENTABLE_TYPES = %w(Post Photo Planting Harvest Seed Observation Job DayUpdate).freeze

  belongs_to :commentable, polymorphic: true, counter_cache: true
  validates :commentable_type, inclusion: { in: COMMENTABLE_TYPES }
  # validates :body, presence: true
  validate :author_is_not_blocked, if: -> { COMMENTABLE_TYPES.include?(commentable_type) }

  VERSION_KEY = 'comments/version'

  after_commit { Rails.cache.delete(VERSION_KEY) }

  # Changes whenever any comment does, for caches that show them.
  def self.version
    Rails.cache.fetch(VERSION_KEY) { SecureRandom.hex(4) }
  end

  scope :post_order, -> { order(created_at: :asc) } # for display on post page

  after_create do
    recipient = commentable.author.id
    sender    = author.id
    # don't send notifications to yourself
    if recipient != sender
      Notification.create(
        recipient_id: recipient,
        sender_id:    sender,
        subject:      "#{author} commented on #{commentable.subject}",
        body:,
        notifiable:   commentable
      )
    end
  end

  after_save :update_author_spam_score

  def to_s
    "#{author.login_name} commented on #{commentable.subject}"
  end

  private

  def update_author_spam_score
    author&.update_spam_score!
  end

  def author_is_not_blocked
    return unless author

    return unless commentable.author.already_blocking?(author)

    errors.add(:base, "You cannot comment on a post of a member who has blocked you.")
  end
end
