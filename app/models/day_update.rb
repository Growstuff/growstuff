# frozen_string_literal: true

# What someone did in a day, as one thing to comment on, so that comments on a day of the friends and
# neighbours feed stay on that day however its things are changed or removed. The feed makes up the day
# from the things done, so there is only a row once someone has commented: until then it is known by its
# key, the member and the day, "42:2026-10-12".
class DayUpdate < ApplicationRecord
  include Commentable

  belongs_to :owner, class_name: 'Member', inverse_of: :day_updates

  default_scope { where(owner_id: Member.select(:id)) } # Only of those who still have an account

  validates :day, presence: true, comparison: { less_than_or_equal_to: -> { Time.zone.today } }

  def self.key(owner_id, day)
    "#{owner_id}:#{day.iso8601}"
  end

  # The row for a key, made if this is the first use of it. An unknown member or a muddled day is not found.
  # Safe to call at the same time as another request for the same key, and inside a transaction: the
  # database's unique index decides, and the loser finds the winner's row.
  def self.from_key(key)
    owner_id, day = key.to_s.split(':', 2)
    owner = Member.find(owner_id)
    date = Date.iso8601(day.to_s)
    find_by(owner:, day: date) || create_or_find_by!(owner:, day: date)
  rescue Date::Error, ActiveRecord::RecordInvalid
    raise ActiveRecord::RecordNotFound, "No day for #{key.inspect}"
  end

  # Whether the feed has anything to show of the day: it has comments, or the owner did something in it.
  # A day either side is allowed for, as dates come through the timeline at midnight in the database's zone.
  def worth_commenting_on?
    return true if comments_count.positive?

    window = (day - 1).beginning_of_day..(day + 1).end_of_day
    TimelineService.query(Neighbours::FEED_KINDS - %i(day_update)).exists?(owner_id:, event_at: window)
  end

  # What a comment on it says it is on, and who to tell.
  def to_s
    I18n.t('day_updates.string', owner: owner.login_name, date: I18n.l(day, format: :long))
  end

  alias subject to_s

  def author
    owner
  end
end
