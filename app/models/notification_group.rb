# frozen_string_literal: true

# A member's notifications about the same thing, shown as one line: "kate, sam and 3 others commented on your
# tomato planting". Notifications are about the same thing when they are the same kind about the same record
# and are either all read or all unread, so that someone new commenting after the others were read is news.
class NotificationGroup
  KEY = %w(noticed_events.type noticed_events.record_type noticed_events.record_id).freeze
  READ = '(noticed_notifications.read_at IS NOT NULL)'
  NAMED = 2
  # Kinds whose record is the member themselves, which is not worth saying.
  ABOUT_THE_MEMBER = %w(follow seed_suggestions).freeze

  attr_reader :latest, :count, :actor_ids

  # A page of a member's groups, the one most recently added to first, for will_paginate.
  def self.page_for(member, page: nil, per_page: 20)
    page ||= 1
    groups = grouped(member)
    total = Noticed::Notification.from(groups.reorder(nil), :groups).count
    WillPaginate::Collection.create(page, per_page, total) do |pager|
      pager.replace(build(groups.limit(pager.per_page).offset(pager.offset)))
    end
  end

  # How many groups have something unread.
  def self.unread_count(member)
    unread = member.notifications.unread.joins(:event).select(*KEY).distinct
    Noticed::Notification.from(unread, :groups).count
  end

  # The group a notification is in.
  def self.containing(notification)
    rows = grouped(notification.recipient).where(*key_conditions(notification.event)).where(read_condition(notification))
    build(rows).first
  end

  def self.grouped(member)
    member.notifications.joins(:event).group(*KEY, READ)
      .select("#{READ} AS is_read", 'MAX(noticed_notifications.id) AS latest_id', 'COUNT(*) AS total',
              'array_agg(noticed_events.actor_id ORDER BY noticed_notifications.id DESC) AS actor_ids')
      .order(Arel.sql('latest_id DESC'))
  end

  def self.build(rows)
    rows = rows.to_a
    latest = Noticed::Notification.includes(event: :record).where(id: rows.map(&:latest_id)).index_by(&:id)
    members = Member.where(id: rows.flat_map { |row| row.actor_ids.compact.uniq.first(NAMED) }).index_by(&:id)
    rows.map { |row| new(latest[row.latest_id], row.total, row.actor_ids, members) }
  end

  # One notification on its own, as an email says what just happened and not the group it is in.
  def self.single(notification)
    actor = notification.actor
    new(notification, 1, [actor&.id], actor ? { actor.id => actor } : {})
  end

  def self.key_conditions(event)
    ['noticed_events.type = ? AND noticed_events.record_type = ? AND noticed_events.record_id = ?',
     event.type, event.record_type, event.record_id]
  end

  def self.read_condition(notification)
    notification.read? ? READ : 'noticed_notifications.read_at IS NULL'
  end

  def initialize(latest, count, actor_ids, members)
    @latest = latest
    @count = count
    @actor_ids = actor_ids.compact.uniq
    @members = members
  end

  delegate :kind, :comment, :created_at, :unread?, :read?, :recipient, to: :latest

  # Those to name, the most recent first.
  def actors
    @actor_ids.first(NAMED).filter_map { |id| @members[id] }
  end

  # How many people did it, which is not how many times if one did it more than once.
  def actor_count
    @actor_ids.size
  end

  # What it was about, if that is something other than the member who was told.
  def topic
    latest.event.record unless ABOUT_THE_MEMBER.include?(kind)
  end

  # Everything in the group that has not been read.
  def mark_as_read
    return if read?

    recipient.notifications.unread.joins(:event).where(*self.class.key_conditions(latest.event)).mark_as_read
  end
end
