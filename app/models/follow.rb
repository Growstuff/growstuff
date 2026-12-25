# frozen_string_literal: true

class Follow < ApplicationRecord
  belongs_to :follower, class_name: "Member", inverse_of: :follows
  belongs_to :followed, class_name: "Member", inverse_of: :inverse_follows
  validates :follower_id, uniqueness: { scope: :followed_id }
  validate :follower_is_not_blocked

  has_noticed_notifications param_name: :follow

  after_create { FollowNotifier.with(record: followed, follow: self).deliver(followed) }

  private

  def follower_is_not_blocked
    return unless follower

    return unless followed.already_blocking?(follower)

    errors.add(:base, "You cannot follow a member who has blocked you.")
  end
end
